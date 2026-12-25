-- One row per ward stay, built from the ward messages.
-- A01 admission, A02 transfer, A03 discharge, A11 admission cancelled, A13 discharge cancelled, A40 records merged.
USE WardFlow;
GO
DROP TABLE IF EXISTS core.ward_stay, core.patient_record;
GO
-- A merged record can be merged again, so follow the chain (up to 5 merges) to the last number.
WITH merges AS (
    SELECT prior_mrn, mrn, 1 AS step FROM staging.ward_events WHERE event_type = 'A40'
    UNION ALL
    SELECT m.prior_mrn, e.mrn, m.step + 1
    FROM merges m JOIN staging.ward_events e ON e.event_type = 'A40' AND e.prior_mrn = m.mrn
    WHERE m.step < 5
),
final AS (
    SELECT prior_mrn, mrn, ROW_NUMBER() OVER (PARTITION BY prior_mrn ORDER BY step DESC) AS n FROM merges
)
SELECT p.mrn AS recorded_mrn, ISNULL(f.mrn, p.mrn) AS patient_mrn,
       CAST(REPLACE(REPLACE(p.nhs_number, 'fake_', ''), ' ', '') AS VARCHAR(20)) AS nhs_number
INTO core.patient_record
FROM staging.patients p LEFT JOIN final f ON f.prior_mrn = p.mrn AND f.n = 1;

ALTER TABLE core.patient_record ALTER COLUMN recorded_mrn VARCHAR(60) NOT NULL;
ALTER TABLE core.patient_record ADD CONSTRAINT pk_patient_record PRIMARY KEY (recorded_mrn);
CREATE INDEX ix_patient_nhs_number ON core.patient_record (nhs_number) INCLUDE (patient_mrn);
GO
CREATE TABLE core.ward_stay (
    visit_number   VARCHAR(12)  NOT NULL,
    stay_number    SMALLINT     NOT NULL,
    patient_mrn    VARCHAR(10)  NOT NULL,
    site_code      VARCHAR(5)   NOT NULL,
    ward_id        VARCHAR(10)  NOT NULL,
    ward_name      VARCHAR(60)  NOT NULL,
    ward_kind      VARCHAR(20)  NOT NULL,
    stay_start     DATETIME2(0) NOT NULL,
    stay_end       DATETIME2(0) NULL,
    end_estimated  BIT          NOT NULL CONSTRAINT df_end_estimated DEFAULT 0,
    CONSTRAINT pk_ward_stay PRIMARY KEY (visit_number, stay_number),
    CONSTRAINT ck_stay_dates CHECK (stay_end >= stay_start)
);
GO
WITH events AS (
    SELECT visit_number, event_type, mrn, site_code, ward,
           CONVERT(DATETIME2(0), event_datetime) AS event_time,
           CONVERT(DATETIME2(0), recorded_datetime) AS recorded_time
    FROM staging.ward_events
    WHERE event_type IN ('A01', 'A02', 'A03', 'A11', 'A13')
),
-- A11 cancels earlier admissions and transfers, A13 cancels earlier discharges.
-- Earlier means by recorded_time, when the message was entered.
live AS (
    SELECT e.*
    FROM events e
    WHERE e.event_type IN ('A01', 'A02', 'A03')
      AND NOT EXISTS (
          SELECT 1 FROM events c
          WHERE c.visit_number = e.visit_number AND c.recorded_time >= e.recorded_time
            AND ((c.event_type = 'A11' AND e.event_type IN ('A01', 'A02')) OR (c.event_type = 'A13' AND e.event_type = 'A03'))
      )
),
arrivals AS (
    SELECT e.visit_number, e.mrn, w.ward_id, w.ward_name, w.kind, w.site_code, e.event_time, e.event_type, e.recorded_time,
           LEAD(e.event_time) OVER (PARTITION BY e.visit_number ORDER BY e.event_time, e.event_type, e.recorded_time) AS next_arrival
    FROM live e
    JOIN staging.ward_names w ON w.raw = e.ward COLLATE Latin1_General_BIN2
    WHERE e.event_type IN ('A01', 'A02')
),
-- If the next move came within five minutes, assume the first one was a mistake and drop it.
moves AS (
    SELECT *, LAG(ward_id) OVER (PARTITION BY visit_number ORDER BY event_time, event_type, recorded_time) AS previous_ward
    FROM arrivals
    WHERE next_arrival IS NULL OR DATEDIFF(SECOND, event_time, next_arrival) > 300
),
discharges AS (
    SELECT visit_number, MAX(event_time) AS discharged FROM live WHERE event_type = 'A03' GROUP BY visit_number
),
stays AS (
    SELECT m.*, d.discharged,
           LEAD(m.event_time) OVER (PARTITION BY m.visit_number ORDER BY m.event_time, m.recorded_time) AS next_move,
           ROW_NUMBER() OVER (PARTITION BY m.visit_number ORDER BY m.event_time, m.recorded_time) AS stay_number
    FROM moves m LEFT JOIN discharges d ON d.visit_number = m.visit_number
    WHERE m.previous_ward IS NULL OR m.previous_ward <> m.ward_id
)
INSERT core.ward_stay (visit_number, stay_number, patient_mrn, site_code, ward_id, ward_name, ward_kind, stay_start, stay_end)
SELECT s.visit_number, s.stay_number, p.patient_mrn, s.site_code, s.ward_id, s.ward_name, s.kind, s.event_time, ISNULL(s.next_move, s.discharged)
FROM stays s JOIN core.patient_record p ON p.recorded_mrn = s.mrn;

CREATE INDEX ix_stay_patient ON core.ward_stay (patient_mrn, stay_start) INCLUDE (ward_kind, ward_name, stay_end);
GO
-- Some discharge messages are missing. If the patient has a later stay, or the visit has had no messages
-- for 28 days, end the stay a day after its last message and flag it as estimated.
WITH last_message AS (
    SELECT visit_number, MAX(CONVERT(DATETIME2(0), event_datetime)) AS last_seen FROM staging.ward_events GROUP BY visit_number
)
UPDATE s
SET stay_end = DATEADD(DAY, 1, l.last_seen), end_estimated = 1
FROM core.ward_stay s
JOIN last_message l ON l.visit_number = s.visit_number
WHERE s.stay_end IS NULL
  AND (l.last_seen < DATEADD(DAY, -28, (SELECT MAX(last_seen) FROM last_message))
       OR EXISTS (SELECT 1 FROM core.ward_stay later WHERE later.patient_mrn = s.patient_mrn AND later.stay_start > s.stay_start));
GO
SELECT COUNT(*) AS stays, COUNT(DISTINCT visit_number) AS visits, SUM(CASE WHEN stay_end IS NULL THEN 1 ELSE 0 END) AS open_stays,
       SUM(CAST(end_estimated AS INT)) AS estimated_ends FROM core.ward_stay;
GO
