-- Broken returns should be blocked. Rolled back at the end.
use WardFlow;
go
set nocount on;
begin transaction;

update report.monthly_return set over_4h_type1 = attendances_type1 + 1 where month_start = '2025-06-01';
exec report.check_return '2025-06-01';
declare @too_many varchar(10) = (select status from report.monthly_return where month_start = '2025-06-01');

update report.monthly_return set attendances_type3 = attendances_type3 - 1 where month_start = '2025-07-01';
exec report.check_return '2025-07-01';
declare @missing_row varchar(10) = (select status from report.monthly_return where month_start = '2025-07-01');

update report.monthly_return set waits_over_12h = admissions_type1 + admissions_type3 + 1 where month_start = '2025-08-01';
exec report.check_return '2025-08-01';
declare @waits varchar(10) = (select status from report.monthly_return where month_start = '2025-08-01');

update top (1) core.ed_attendance set arrival = dateadd(day, 1, departure) where departure >= '2025-09-01' and departure < '2025-10-01';
exec report.check_return '2025-09-01';
declare @backwards varchar(10) = (select status from report.monthly_return where month_start = '2025-09-01');

exec report.build_return '2030-01-01';
declare @empty int = (select count(*) from report.return_check where month_start = '2030-01-01' and severity = 'block');

rollback;

if @too_many <> 'blocked'    throw 51100, 'More breaches than attendances was not blocked.', 1;
if @missing_row <> 'blocked' throw 51101, 'A return that misses a record was not blocked.', 1;
if @waits <> 'blocked'       throw 51102, 'More bed waits than admissions was not blocked.', 1;
if @backwards <> 'blocked'   throw 51106, 'A departure before the arrival was not blocked.', 1;
if @empty <> 1               throw 51103, 'A month with no data was not blocked.', 1;

-- Work out the totals again from the attendances: month of departure, and waits in seconds.
drop table if exists #expected;
select eomonth(e.departure) as month_end,
       count(case when e.department_type = 'Type 1' then 1 end) as type1,
       count(case when e.department_type = 'Type 3' then 1 end) as type3,
       count(case when e.department_type = 'Type 1' and e.departure > dateadd(hour, 4, e.arrival) then 1 end) as over_4h_type1,
       count(case when e.department_type = 'Type 3' and e.departure > dateadd(hour, 4, e.arrival) then 1 end) as over_4h_type3,
       count(case when e.departure > dateadd(hour, 4, e.decision_to_admit)
                   and e.departure <= dateadd(hour, 12, e.decision_to_admit) then 1 end) as waits_4_to_12h,
       count(case when e.departure > dateadd(hour, 12, e.decision_to_admit) then 1 end) as waits_over_12h,
       count(case when e.department_type = 'Type 1' then e.decision_to_admit end) as admissions_type1,
       count(case when e.department_type = 'Type 3' then e.decision_to_admit end) as admissions_type3
into #expected
from core.ed_attendance e
where e.departure < '2026-04-01'
group by eomonth(e.departure);

if (select count(*) from #expected) <> 36 or (select count(*) from report.monthly_return) <> 36
    throw 51104, 'The return should have 36 months.', 1;

if exists (
    select month_end, type1, type3, over_4h_type1, over_4h_type3,
           waits_4_to_12h, waits_over_12h, admissions_type1, admissions_type3
    from #expected
    except
    select eomonth(month_start), attendances_type1, attendances_type3, over_4h_type1, over_4h_type3,
           waits_4_to_12h, waits_over_12h, admissions_type1, admissions_type3
    from report.monthly_return
) throw 51105, 'The return does not match the attendance records.', 1;

print 'Monthly return checks passed.';
go
