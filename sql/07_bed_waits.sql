-- Where and when admitted patients wait longest between the decision to admit and reaching a ward.
USE WardFlow;
GO
CREATE OR ALTER VIEW report.bed_wait AS
SELECT attendance_id, arrival, decision_to_admit, first_ward, ward_arrival,
       DATEPART(HOUR, decision_to_admit) AS decision_hour,
       DATEDIFF(MINUTE, decision_to_admit, ward_arrival) / 60.0 AS hours_waited
FROM core.ed_attendance
WHERE ward_arrival > decision_to_admit;
GO
WITH medians AS (
    SELECT first_ward, hours_waited,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_waited) OVER (PARTITION BY first_ward) AS median_hours
    FROM report.bed_wait
)
SELECT first_ward, COUNT(*) AS patients, CAST(MAX(median_hours) AS DECIMAL(5,1)) AS median_hours,
       SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END) AS over_12h,
       CAST(100.0 * SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS over_12h_pct,
       CAST(100.0 * SUM(SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END)) OVER (ORDER BY SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END) DESC, first_ward)
            / SUM(SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END)) OVER () AS DECIMAL(5,1)) AS running_share_of_over_12h
FROM medians
GROUP BY first_ward
HAVING COUNT(*) >= 50
ORDER BY over_12h DESC, first_ward;

WITH medians AS (
    SELECT decision_hour, hours_waited,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY hours_waited) OVER (PARTITION BY decision_hour) AS median_hours
    FROM report.bed_wait
)
SELECT decision_hour, COUNT(*) AS patients, CAST(MAX(median_hours) AS DECIMAL(5,1)) AS median_hours,
       CAST(100.0 * SUM(CASE WHEN hours_waited > 12 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS over_12h_pct
FROM medians GROUP BY decision_hour ORDER BY decision_hour;
GO
