-- Compares the corrected departure times with the true ones in the answers schema.
USE WardFlow;
GO
SET NOCOUNT ON;
DECLARE @wrong INT, @fixed INT, @matched INT, @right_visit INT, @recorded DECIMAL(5,2), @corrected DECIMAL(5,2), @true DECIMAL(5,2);

-- M-ED-03 is the data set's code for records closed when the admission was typed in.
WITH answer AS (
    SELECT row_key, CONVERT(DATETIME2(0), original_value) AS true_departure FROM answers.known_errors WHERE mess_id = 'M-ED-03'
)
SELECT @wrong = COUNT(a.row_key), @fixed = SUM(CASE WHEN ABS(DATEDIFF(SECOND, e.departure, a.true_departure)) <= 60 THEN 1 ELSE 0 END),
       @recorded  = 100.0 * SUM(CASE WHEN e.department_type = 'Type 1' AND DATEDIFF(MINUTE, e.arrival, e.recorded_departure) <= 240 THEN 1 ELSE 0 END) / SUM(CASE WHEN e.department_type = 'Type 1' THEN 1 ELSE 0 END),
       @corrected = 100.0 * SUM(CASE WHEN e.department_type = 'Type 1' AND DATEDIFF(MINUTE, e.arrival, e.departure) <= 240 THEN 1 ELSE 0 END) / SUM(CASE WHEN e.department_type = 'Type 1' THEN 1 ELSE 0 END),
       @true      = 100.0 * SUM(CASE WHEN e.department_type = 'Type 1' AND DATEDIFF(MINUTE, e.arrival, ISNULL(a.true_departure, e.recorded_departure)) <= 240 THEN 1 ELSE 0 END) / SUM(CASE WHEN e.department_type = 'Type 1' THEN 1 ELSE 0 END)
FROM core.ed_attendance e LEFT JOIN answer a ON a.row_key = e.attendance_id;

SELECT @matched = COUNT(*), @right_visit = SUM(CASE WHEN s.uec_activity_identifier = e.attendance_id THEN 1 ELSE 0 END)
FROM core.ed_attendance e LEFT JOIN answers.spells s ON s.visit_number = e.visit_number
WHERE e.visit_number IS NOT NULL;

SELECT @wrong AS wrong_departures, @fixed AS fixed_to_the_minute, @matched AS matched_to_a_visit, @right_visit AS right_visit,
       @recorded AS recorded_pct, @corrected AS corrected_pct, @true AS true_pct;

-- M-ED-04 is departures recorded just inside four hours. Ward records can't correct these.
SELECT COUNT(*) AS recorded_just_inside_4h,
       SUM(CASE WHEN DATEDIFF(MINUTE, e.arrival, CONVERT(DATETIME2(0), k.original_value)) > 240 THEN 1 ELSE 0 END) AS really_over_4h
FROM answers.known_errors k
JOIN core.ed_attendance e ON e.attendance_id = k.row_key
WHERE k.mess_id = 'M-ED-04';

IF @fixed < 0.9 * @wrong OR @right_visit < 0.99 * @matched OR ABS(@corrected - @true) > 0.5
    THROW 51001, 'Corrected departures are less accurate than expected.', 1;
GO
