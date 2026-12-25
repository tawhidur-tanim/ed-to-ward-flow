-- Many A&E records were closed when the admission was typed in, while the patient was still waiting.
-- Use the ward arrival time as the departure when it is later.
USE WardFlow;
GO
DROP TABLE IF EXISTS core.ed_attendance;
GO
CREATE TABLE core.ed_attendance (
    attendance_id        VARCHAR(12)  NOT NULL CONSTRAINT pk_ed_attendance PRIMARY KEY,
    patient_mrn          VARCHAR(10)  NULL,
    department_type      CHAR(6)      NOT NULL,
    attendance_category  CHAR(1)      NULL,
    arrival              DATETIME2(0) NOT NULL,
    decision_to_admit    DATETIME2(0) NULL,
    recorded_departure   DATETIME2(0) NOT NULL,
    visit_number         VARCHAR(12)  NULL,
    first_ward           VARCHAR(60)  NULL,
    ward_arrival         DATETIME2(0) NULL,
    -- Ignore a ward arrival before the recorded departure, the ward record may have been opened early.
    departure AS CASE WHEN ward_arrival > recorded_departure THEN ward_arrival ELSE recorded_departure END PERSISTED
);
GO
INSERT core.ed_attendance (attendance_id, patient_mrn, department_type, attendance_category, arrival, decision_to_admit, recorded_departure)
SELECT e.uec_activity_identifier, COALESCE(m.patient_mrn, n.patient_mrn),
       CASE WHEN e.uec_activity_type = 'UTC' THEN 'Type 3' ELSE 'Type 1' END, e.attendance_category,
       e.activity_start_datetime, e.decided_to_admit_datetime, e.activity_end_timestamp
FROM staging.ed_attendances e
LEFT JOIN core.patient_record m ON m.recorded_mrn = e.mrn
-- No hospital number, so try the NHS number. Skip it if more than one patient has it.
OUTER APPLY (
    SELECT MIN(r.patient_mrn) AS patient_mrn FROM core.patient_record r
    WHERE e.mrn IS NULL AND r.nhs_number = CAST(REPLACE(REPLACE(e.nhs_number, 'fake_', ''), ' ', '') AS VARCHAR(20))
    HAVING COUNT(DISTINCT r.patient_mrn) = 1
) n;

CREATE INDEX ix_ed_patient ON core.ed_attendance (patient_mrn, decision_to_admit) WHERE decision_to_admit IS NOT NULL;
GO
-- Match each admission to the ward visit that started closest to the decision to admit.
-- attendance_choice stops two attendances using the same visit.
WITH visits AS (
    SELECT visit_number, patient_mrn, MIN(stay_start) AS visit_start,
           MIN(CASE WHEN ward_name <> 'ED' THEN stay_start END) AS ward_arrival
    FROM core.ward_stay GROUP BY visit_number, patient_mrn
),
candidates AS (
    SELECT e.attendance_id, v.visit_number, v.ward_arrival,
           ROW_NUMBER() OVER (PARTITION BY e.attendance_id ORDER BY ABS(DATEDIFF(SECOND, e.decision_to_admit, v.visit_start))) AS visit_choice,
           ROW_NUMBER() OVER (PARTITION BY v.visit_number ORDER BY ABS(DATEDIFF(SECOND, e.decision_to_admit, v.visit_start))) AS attendance_choice
    FROM core.ed_attendance e
    JOIN visits v ON v.patient_mrn = e.patient_mrn
                 AND v.visit_start BETWEEN DATEADD(HOUR, -1, e.decision_to_admit) AND DATEADD(HOUR, 48, e.decision_to_admit)
    WHERE e.decision_to_admit IS NOT NULL
)
UPDATE e
SET visit_number = c.visit_number, ward_arrival = c.ward_arrival, first_ward = s.ward_name
FROM core.ed_attendance e
JOIN candidates c ON c.attendance_id = e.attendance_id AND c.visit_choice = 1 AND c.attendance_choice = 1
OUTER APPLY (SELECT TOP 1 w.ward_name FROM core.ward_stay w WHERE w.visit_number = c.visit_number AND w.ward_name <> 'ED' ORDER BY w.stay_start) s;
GO
SELECT COUNT(*) AS admitted, COUNT(visit_number) AS matched_to_a_ward_visit,
       SUM(CASE WHEN departure > recorded_departure THEN 1 ELSE 0 END) AS departure_moved_later,
       SUM(CASE WHEN DATEDIFF(MINUTE, recorded_departure, departure) > 15 THEN 1 ELSE 0 END) AS moved_by_over_15_minutes
FROM core.ed_attendance WHERE decision_to_admit IS NOT NULL;
GO
