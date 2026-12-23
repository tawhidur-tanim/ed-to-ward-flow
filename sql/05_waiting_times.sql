-- Four-hour performance and both 12-hour measures, as recorded and corrected.
USE WardFlow;
GO
CREATE OR ALTER VIEW report.waiting_times AS
SELECT DATEFROMPARTS(YEAR(e.arrival), MONTH(e.arrival), 1) AS month_start, e.department_type, v.version,
       COUNT(*) AS attendances,
       SUM(CASE WHEN DATEDIFF(MINUTE, e.arrival, v.departure) > 240 THEN 1 ELSE 0 END) AS over_4h,
       SUM(CASE WHEN DATEDIFF(SECOND, e.arrival, v.departure) > 43200 THEN 1 ELSE 0 END) AS over_12h_from_arrival,
       SUM(CASE WHEN DATEDIFF(SECOND, e.decision_to_admit, v.departure) > 43200 THEN 1 ELSE 0 END) AS over_12h_from_decision,
       SUM(CASE WHEN DATEDIFF(SECOND, e.decision_to_admit, v.departure) > 14400 THEN 1 ELSE 0 END) AS over_4h_from_decision,
       COUNT(e.decision_to_admit) AS admitted
FROM core.ed_attendance e
CROSS APPLY (VALUES ('recorded', e.recorded_departure), ('corrected', e.departure)) v (version, departure)
GROUP BY DATEFROMPARTS(YEAR(e.arrival), MONTH(e.arrival), 1), e.department_type, v.version;
GO
SELECT department_type, version, SUM(attendances) AS attendances,
       CAST(100 - 100.0 * SUM(over_4h) / SUM(attendances) AS DECIMAL(5,1)) AS within_4h_pct,
       SUM(over_12h_from_arrival) AS over_12h_from_arrival,
       SUM(over_12h_from_decision) AS over_12h_from_decision
FROM report.waiting_times
GROUP BY department_type, version
ORDER BY department_type, version DESC;

-- Months side by side for the major A&E.
SELECT month_start,
       CAST(100 - 100.0 * SUM(CASE WHEN version = 'recorded' THEN over_4h END) / SUM(CASE WHEN version = 'recorded' THEN attendances END) AS DECIMAL(5,1)) AS recorded_4h_pct,
       CAST(100 - 100.0 * SUM(CASE WHEN version = 'corrected' THEN over_4h END) / SUM(CASE WHEN version = 'corrected' THEN attendances END) AS DECIMAL(5,1)) AS corrected_4h_pct,
       SUM(CASE WHEN version = 'recorded' THEN over_12h_from_decision END) AS recorded_12h,
       SUM(CASE WHEN version = 'corrected' THEN over_12h_from_decision END) AS corrected_12h
FROM report.waiting_times
WHERE department_type = 'Type 1'
GROUP BY month_start ORDER BY month_start;
GO
