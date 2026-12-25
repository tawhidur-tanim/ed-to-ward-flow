-- Compares the corrected departure times with the true ones in the answers schema.
use WardFlow;
go
set nocount on;
declare @wrong int, @fixed int, @matched int, @right_visit int, @recorded decimal(5,2), @corrected decimal(5,2), @true decimal(5,2);

-- M-ED-03 is the data set's code for records closed when the admission was typed in.
with answer as (
    select row_key, convert(datetime2(0), original_value) as true_departure from answers.known_errors where mess_id = 'M-ED-03'
)
select @wrong = count(a.row_key), @fixed = sum(case when abs(datediff(second, e.departure, a.true_departure)) <= 60 then 1 else 0 end),
       @recorded  = 100.0 * sum(case when e.department_type = 'Type 1' and datediff(minute, e.arrival, e.recorded_departure) <= 240 then 1 else 0 end) / sum(case when e.department_type = 'Type 1' then 1 else 0 end),
       @corrected = 100.0 * sum(case when e.department_type = 'Type 1' and datediff(minute, e.arrival, e.departure) <= 240 then 1 else 0 end) / sum(case when e.department_type = 'Type 1' then 1 else 0 end),
       @true      = 100.0 * sum(case when e.department_type = 'Type 1' and datediff(minute, e.arrival, isnull(a.true_departure, e.recorded_departure)) <= 240 then 1 else 0 end) / sum(case when e.department_type = 'Type 1' then 1 else 0 end)
from core.ed_attendance e left join answer a on a.row_key = e.attendance_id;

select @matched = count(*), @right_visit = sum(case when s.uec_activity_identifier = e.attendance_id then 1 else 0 end)
from core.ed_attendance e left join answers.spells s on s.visit_number = e.visit_number
where e.visit_number is not null;

select @wrong as wrong_departures, @fixed as fixed_to_the_minute, @matched as matched_to_a_visit, @right_visit as right_visit,
       @recorded as recorded_pct, @corrected as corrected_pct, @true as true_pct;

-- M-ED-04 is departures recorded just inside four hours. Ward records can't correct these.
select count(*) as recorded_just_inside_4h,
       sum(case when datediff(minute, e.arrival, convert(datetime2(0), k.original_value)) > 240 then 1 else 0 end) as really_over_4h
from answers.known_errors k
join core.ed_attendance e on e.attendance_id = k.row_key
where k.mess_id = 'M-ED-04';

if @fixed < 0.9 * @wrong or @right_visit < 0.99 * @matched or abs(@corrected - @true) > 0.5
    throw 51001, 'Corrected departures are less accurate than expected.', 1;
go
