-- The tables the Power BI report reads. Major A&E only.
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
-- Hours waited for a bed, one row per admitted patient who reached a ward.
CREATE OR ALTER VIEW report.dashboard_bed_wait AS
SELECT b.attendance_id, DATEFROMPARTS(YEAR(b.arrival), MONTH(b.arrival), 1) AS month_start, b.first_ward, b.decision_hour,
       CAST(b.hours_waited AS DECIMAL(9,4)) AS hours_waited,
       CASE WHEN b.hours_waited > 12 THEN 1 ELSE 0 END AS over_12h,
       CASE WHEN COUNT(*) OVER (PARTITION BY b.first_ward) >= 50 THEN 1 ELSE 0 END AS ward_has_50_patients
FROM report.bed_wait b
JOIN core.ed_attendance e ON e.attendance_id = b.attendance_id
WHERE e.department_type = 'Type 1';
GO
