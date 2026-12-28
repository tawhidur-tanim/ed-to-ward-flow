-- Views for the Power BI report. Major A&E (Type 1) only.
use WardFlow;
go
create or alter view report.dashboard_month as
select month_start, version, attendances, over_4h, over_12h_from_arrival, over_12h_from_decision
from report.waiting_times
where department_type = 'Type 1';
go
create or alter view report.dashboard_calendar as
select distinct month_start, format(month_start, 'MMM yyyy', 'en-GB') as month_name,
       concat(year(dateadd(month, -3, month_start)), '/', format(dateadd(month, 9, month_start), 'yy')) as financial_year
from report.dashboard_month;
go
create or alter view report.dashboard_version as
select version, version_name, version_order
from (values ('recorded', 'As recorded', 1), ('corrected', 'Corrected', 2)) v (version, version_name, version_order);
go
create or alter view report.dashboard_bed_wait as
select b.attendance_id, datefromparts(year(b.arrival), month(b.arrival), 1) as month_start, b.first_ward, b.decision_hour,
       cast(b.hours_waited as decimal(9,4)) as hours_waited,
       case when b.hours_waited > 12 then 1 else 0 end as over_12h,
       case when count(*) over (partition by b.first_ward) >= 50 then 1 else 0 end as ward_has_50_patients
from report.bed_wait b
join core.ed_attendance e on e.attendance_id = b.attendance_id
where e.department_type = 'Type 1';
go
-- Bed waits over 12 hours by month.
select month_start, count(*) as patients, sum(over_12h) as over_12h,
       cast(100.0 * sum(over_12h) / count(*) as decimal(5,1)) as over_12h_pct
from report.dashboard_bed_wait
group by month_start order by month_start;
go
