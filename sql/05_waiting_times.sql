-- 4-hour and 12-hour waits by month, with recorded and corrected departure times.
use WardFlow;
go
create or alter view report.waiting_times as
select datefromparts(year(e.arrival), month(e.arrival), 1) as month_start, e.department_type, v.version,
       count(*) as attendances,
       sum(case when datediff(minute, e.arrival, v.departure) > 240 then 1 else 0 end) as over_4h,
       sum(case when datediff(second, e.arrival, v.departure) > 43200 then 1 else 0 end) as over_12h_from_arrival,
       sum(case when datediff(second, e.decision_to_admit, v.departure) > 43200 then 1 else 0 end) as over_12h_from_decision,
       sum(case when datediff(second, e.decision_to_admit, v.departure) > 14400 then 1 else 0 end) as over_4h_from_decision,
       count(e.decision_to_admit) as admitted
from core.ed_attendance e
cross apply (values ('recorded', e.recorded_departure), ('corrected', e.departure)) v (version, departure)
group by datefromparts(year(e.arrival), month(e.arrival), 1), e.department_type, v.version;
go
select department_type, version, sum(attendances) as attendances,
       cast(100 - 100.0 * sum(over_4h) / sum(attendances) as decimal(5,1)) as within_4h_pct,
       sum(over_12h_from_arrival) as over_12h_from_arrival,
       sum(over_12h_from_decision) as over_12h_from_decision
from report.waiting_times
group by department_type, version
order by department_type, version desc;

-- Type 1 is the major A&E.
select r.month_start,
       cast(100 - 100.0 * r.over_4h / r.attendances as decimal(5,1)) as recorded_4h_pct,
       cast(100 - 100.0 * c.over_4h / c.attendances as decimal(5,1)) as corrected_4h_pct,
       r.over_12h_from_decision as recorded_12h, c.over_12h_from_decision as corrected_12h
from report.waiting_times r
join report.waiting_times c on c.month_start = r.month_start and c.department_type = r.department_type and c.version = 'corrected'
where r.department_type = 'Type 1' and r.version = 'recorded'
order by r.month_start;
go
