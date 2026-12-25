-- Views for the Power BI report. Major A&E (Type 1) only.
USE WardFlow;
GO
CREATE OR ALTER VIEW report.dashboard_month AS
SELECT month_start, version, attendances, over_4h, over_12h_from_arrival, over_12h_from_decision
FROM report.waiting_times
WHERE department_type = 'Type 1';
GO
CREATE OR ALTER VIEW report.dashboard_calendar AS
SELECT DISTINCT month_start, FORMAT(month_start, 'MMM yyyy') AS month_name,
       CONCAT(YEAR(DATEADD(MONTH, -3, month_start)), '/', FORMAT(DATEADD(MONTH, 9, month_start), 'yy')) AS financial_year
FROM report.dashboard_month;
GO
CREATE OR ALTER VIEW report.dashboard_version AS
SELECT version, version_name, version_order
FROM (VALUES ('recorded', 'As recorded', 1), ('corrected', 'Corrected', 2)) v (version, version_name, version_order);
GO
CREATE OR ALTER VIEW report.dashboard_bed_wait AS
SELECT b.attendance_id, DATEFROMPARTS(YEAR(b.arrival), MONTH(b.arrival), 1) AS month_start, b.first_ward, b.decision_hour,
       CAST(b.hours_waited AS DECIMAL(9,4)) AS hours_waited,
       CASE WHEN b.hours_waited > 12 THEN 1 ELSE 0 END AS over_12h,
       CASE WHEN COUNT(*) OVER (PARTITION BY b.first_ward) >= 50 THEN 1 ELSE 0 END AS ward_has_50_patients
FROM report.bed_wait b
JOIN core.ed_attendance e ON e.attendance_id = b.attendance_id
WHERE e.department_type = 'Type 1';
GO
-- Bed waits over 12 hours by month. January is the worst month each winter.
SELECT month_start, COUNT(*) AS patients, SUM(over_12h) AS over_12h,
       CAST(100.0 * SUM(over_12h) / COUNT(*) AS DECIMAL(5,1)) AS over_12h_pct
FROM report.dashboard_bed_wait
GROUP BY month_start ORDER BY month_start;
GO
