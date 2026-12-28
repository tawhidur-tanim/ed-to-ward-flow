-- Compares the corrected departure times with the true ones in the answers schema.
use WardFlow;
go
set nocount on;
declare @wrong int, @fixed int, @matched int, @right_visit int, @recorded decimal(5,2), @corrected decimal(5,2), @true decimal(5,2);

-- M-ED-03 is the data set's code for records closed when the admission was typed in.
drop table if exists #departures;
select e.department_type, e.arrival, e.recorded_departure, e.departure,
       convert(datetime2(0), k.original_value) as true_departure
into #departures
from core.ed_attendance e
left join answers.known_errors k on k.row_key = e.attendance_id and k.mess_id = 'M-ED-03';

select @wrong = count(*), @fixed = sum(case when abs(datediff(second, departure, true_departure)) <= 60 then 1 else 0 end)
from #departures where true_departure is not null;

select @recorded  = 100 * avg(case when datediff(minute, arrival, recorded_departure) <= 240 then 1.0 else 0 end),
       @corrected = 100 * avg(case when datediff(minute, arrival, departure) <= 240 then 1.0 else 0 end),
       @true      = 100 * avg(case when datediff(minute, arrival, isnull(true_departure, recorded_departure)) <= 240 then 1.0 else 0 end)
from #departures where department_type = 'Type 1';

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

if @wrong = 0 or @matched = 0 or @fixed < 0.9 * @wrong or @right_visit < 0.99 * @matched or abs(@corrected - @true) > 0.5
    throw 51001, 'Corrected departures are less accurate than expected.', 1;

-- The four figures in the README.
if (select isnull(sum(over_12h_from_decision), 0) from report.waiting_times where department_type = 'Type 1' and version = 'recorded') <> 334
   or (select isnull(sum(over_12h_from_decision), 0) from report.waiting_times where department_type = 'Type 1' and version = 'corrected') <> 829
   or round(@recorded, 1) <> 68.3 or round(@corrected, 1) <> 60.0
    throw 51002, 'A figure in the README is out of date.', 1;
go
