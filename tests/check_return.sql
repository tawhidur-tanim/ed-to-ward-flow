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

exec report.build_return '2030-01-01';
declare @empty int = (select count(*) from report.return_check where month_start = '2030-01-01' and severity = 'block');

rollback;

if @too_many <> 'blocked'    throw 51100, 'More breaches than attendances was not blocked.', 1;
if @missing_row <> 'blocked' throw 51101, 'A return that misses a record was not blocked.', 1;
if @waits <> 'blocked'       throw 51102, 'More bed waits than admissions was not blocked.', 1;
if @empty <> 1               throw 51103, 'A month with no data was not blocked.', 1;

-- The return and report.waiting_times should give the same totals.
if exists (
    select 1 from report.monthly_return r
    join (select month_start, sum(attendances) as attendances, sum(over_4h) as over_4h, sum(over_12h_from_decision) as over_12h
          from report.waiting_times where version = 'corrected' group by month_start) w on w.month_start = r.month_start
    where r.attendances_type1 + r.attendances_type3 <> w.attendances or r.over_4h_type1 + r.over_4h_type3 <> w.over_4h or r.waits_over_12h <> w.over_12h
) throw 51104, 'The return does not match the waiting times.', 1;

print 'Monthly return checks passed.';
go
