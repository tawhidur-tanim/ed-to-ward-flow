-- Practice version of the monthly A&E return, using the corrected times. Not a real submission.
-- Warnings don't stop a month being marked ready, only 'block' checks do.
USE WardFlow;
GO
DROP TABLE IF EXISTS report.return_check, report.monthly_return;
GO
CREATE TABLE report.monthly_return (
    month_start               DATE NOT NULL,
    site_code                 VARCHAR(5) NOT NULL,
    attendances_type1         INT NOT NULL,
    attendances_type3         INT NOT NULL,
    over_4h_type1             INT NOT NULL,
    over_4h_type3             INT NOT NULL,
    waits_4_to_12h            INT NOT NULL,   -- from the decision to admit
    waits_over_12h            INT NOT NULL,   -- from the decision to admit
    admissions_type1          INT NOT NULL,
    admissions_type3          INT NOT NULL,
    status                    VARCHAR(10) NOT NULL CONSTRAINT df_return_status DEFAULT 'draft',
    CONSTRAINT pk_monthly_return PRIMARY KEY (month_start, site_code)
);
CREATE TABLE report.return_check (
    month_start  DATE NOT NULL,
    site_code    VARCHAR(5) NOT NULL,
    check_name   VARCHAR(60) NOT NULL,
    severity     VARCHAR(7) NOT NULL,   -- block or warning
    detail       VARCHAR(200) NOT NULL,
    CONSTRAINT pk_return_check PRIMARY KEY (month_start, site_code, check_name)
);
GO
CREATE OR ALTER PROCEDURE report.check_return @month DATE
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRANSACTION;
    DELETE report.return_check WHERE month_start = @month;

    IF NOT EXISTS (SELECT 1 FROM report.monthly_return WHERE month_start = @month)
        INSERT report.return_check VALUES (@month, 'RZ901', 'no data for the month', 'block', 'No attendances were found');

    INSERT report.return_check
    SELECT r.month_start, r.site_code, c.check_name, c.severity, c.detail
    FROM report.monthly_return r
    OUTER APPLY (
        SELECT AVG(1.0 * (p.attendances_type1 + p.attendances_type3)) AS usual FROM report.monthly_return p
        WHERE p.site_code = r.site_code AND p.month_start BETWEEN DATEADD(MONTH, -6, r.month_start) AND DATEADD(MONTH, -1, r.month_start)
        HAVING COUNT(*) = 6
    ) h
    CROSS APPLY (
        SELECT COUNT(*) AS total, SUM(CASE WHEN departure < arrival THEN 1 ELSE 0 END) AS backwards,
               SUM(CASE WHEN decision_to_admit IS NOT NULL AND visit_number IS NULL THEN 1 ELSE 0 END) AS unmatched,
               SUM(CASE WHEN decision_to_admit IS NOT NULL THEN 1 ELSE 0 END) AS admitted
        FROM core.ed_attendance
        WHERE arrival >= r.month_start AND arrival < DATEADD(MONTH, 1, r.month_start)
    ) s
    CROSS APPLY (VALUES
        ('waits over 4 hours exceed attendances', 'block', CONCAT(r.over_4h_type1, ' of ', r.attendances_type1, ' and ', r.over_4h_type3, ' of ', r.attendances_type3),
            CASE WHEN r.over_4h_type1 > r.attendances_type1 OR r.over_4h_type3 > r.attendances_type3 THEN 1 ELSE 0 END),
        ('waits for a bed exceed admissions', 'block', CONCAT(r.waits_4_to_12h + r.waits_over_12h, ' waits, ', r.admissions_type1 + r.admissions_type3, ' admissions'),
            CASE WHEN r.waits_4_to_12h + r.waits_over_12h > r.admissions_type1 + r.admissions_type3 THEN 1 ELSE 0 END),
        ('return does not match the records', 'block', CONCAT(r.attendances_type1 + r.attendances_type3, ' in the return, ', s.total, ' records'),
            CASE WHEN r.attendances_type1 + r.attendances_type3 <> s.total THEN 1 ELSE 0 END),
        ('departure before arrival', 'block', CONCAT(s.backwards, ' records'), CASE WHEN s.backwards > 0 THEN 1 ELSE 0 END),
        ('attendances far from the last six months', 'warning', CONCAT(r.attendances_type1 + r.attendances_type3, ' against a usual ', CAST(h.usual AS INT)),
            CASE WHEN ABS(r.attendances_type1 + r.attendances_type3 - h.usual) > 0.15 * h.usual THEN 1 ELSE 0 END),
        ('admitted patients with no ward visit', 'warning', CONCAT(s.unmatched, ' of ', s.admitted, ' have only the A&E departure time'),
            CASE WHEN s.unmatched > 0.03 * s.admitted THEN 1 ELSE 0 END)
    ) c (check_name, severity, detail, failed)
    WHERE r.month_start = @month AND c.failed = 1;

    UPDATE r
    SET status = CASE WHEN EXISTS (SELECT 1 FROM report.return_check c WHERE c.month_start = r.month_start AND c.site_code = r.site_code AND c.severity = 'block')
                      THEN 'blocked' ELSE 'ready' END
    FROM report.monthly_return r WHERE r.month_start = @month;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE report.build_return @month DATE
AS
BEGIN
    SET NOCOUNT, XACT_ABORT ON;
    BEGIN TRANSACTION;
    DELETE report.monthly_return WHERE month_start = @month;

    INSERT report.monthly_return (month_start, site_code, attendances_type1, attendances_type3, over_4h_type1, over_4h_type3,
                                  waits_4_to_12h, waits_over_12h, admissions_type1, admissions_type3)
    SELECT @month, 'RZ901',
           SUM(CASE WHEN department_type = 'Type 1' THEN 1 ELSE 0 END),
           SUM(CASE WHEN department_type = 'Type 3' THEN 1 ELSE 0 END),
           SUM(CASE WHEN department_type = 'Type 1' AND DATEDIFF(MINUTE, arrival, departure) > 240 THEN 1 ELSE 0 END),
           SUM(CASE WHEN department_type = 'Type 3' AND DATEDIFF(MINUTE, arrival, departure) > 240 THEN 1 ELSE 0 END),
           SUM(CASE WHEN DATEDIFF(SECOND, decision_to_admit, departure) BETWEEN 14401 AND 43200 THEN 1 ELSE 0 END),
           SUM(CASE WHEN DATEDIFF(SECOND, decision_to_admit, departure) > 43200 THEN 1 ELSE 0 END),
           SUM(CASE WHEN department_type = 'Type 1' AND decision_to_admit IS NOT NULL THEN 1 ELSE 0 END),
           SUM(CASE WHEN department_type = 'Type 3' AND decision_to_admit IS NOT NULL THEN 1 ELSE 0 END)
    FROM core.ed_attendance
    WHERE arrival >= @month AND arrival < DATEADD(MONTH, 1, @month)
    HAVING COUNT(*) > 0;
    COMMIT;

    EXEC report.check_return @month;
END
GO
DECLARE @month DATE = '2023-04-01';
WHILE @month <= '2026-03-01'
BEGIN
    EXEC report.build_return @month;
    SET @month = DATEADD(MONTH, 1, @month);
END

SELECT status, COUNT(*) AS months FROM report.monthly_return GROUP BY status;
SELECT month_start, check_name, severity, detail FROM report.return_check ORDER BY month_start;
SELECT TOP 6 * FROM report.monthly_return ORDER BY month_start DESC;
GO
