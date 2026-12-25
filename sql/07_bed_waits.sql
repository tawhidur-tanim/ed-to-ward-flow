-- Bed waits (decision to admit until reaching a ward) by ward and by hour of the day.
use WardFlow;
go
create or alter view report.bed_wait as
select attendance_id, arrival, decision_to_admit, first_ward, ward_arrival,
       datepart(hour, decision_to_admit) as decision_hour,
       datediff(minute, decision_to_admit, ward_arrival) / 60.0 as hours_waited
from core.ed_attendance
where ward_arrival > decision_to_admit;
go
with medians as (
    select first_ward, hours_waited,
           percentile_cont(0.5) within group (order by hours_waited) over (partition by first_ward) as median_hours
    from report.bed_wait
)
select first_ward, count(*) as patients, cast(max(median_hours) as decimal(5,1)) as median_hours,
       sum(case when hours_waited > 12 then 1 else 0 end) as over_12h,
       cast(100.0 * sum(case when hours_waited > 12 then 1 else 0 end) / count(*) as decimal(5,1)) as over_12h_pct,
       cast(100.0 * sum(sum(case when hours_waited > 12 then 1 else 0 end)) over (order by sum(case when hours_waited > 12 then 1 else 0 end) desc, first_ward)
            / sum(sum(case when hours_waited > 12 then 1 else 0 end)) over () as decimal(5,1)) as running_share_of_over_12h
from medians
group by first_ward
having count(*) >= 50
order by over_12h desc, first_ward;

with medians as (
    select decision_hour, hours_waited,
           percentile_cont(0.5) within group (order by hours_waited) over (partition by decision_hour) as median_hours
    from report.bed_wait
)
select decision_hour, count(*) as patients, cast(max(median_hours) as decimal(5,1)) as median_hours,
       cast(100.0 * sum(case when hours_waited > 12 then 1 else 0 end) / count(*) as decimal(5,1)) as over_12h_pct
from medians group by decision_hour order by decision_hour;
go
