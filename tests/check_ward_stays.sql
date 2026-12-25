-- Compares the rebuilt stays with the data set's answers. A stay matches if it starts within an hour.
use WardFlow;
go
set nocount on;
declare @found decimal(5,2), @real decimal(5,2), @census decimal(5,2);

select @found = 100.0 * count(s.visit_number) / count(*)
from answers.stays t
outer apply (select top 1 s.visit_number from core.ward_stay s
             where s.visit_number = t.visit_number and s.ward_name = t.ward
               and abs(datediff(minute, s.stay_start, convert(datetime2(0), t.[from]))) <= 60) s;

select @real = 100.0 * count(t.visit_number) / count(*)
from core.ward_stay s
outer apply (select top 1 t.visit_number from answers.stays t
             where t.visit_number = s.visit_number and t.ward = s.ward_name
               and abs(datediff(minute, s.stay_start, convert(datetime2(0), t.[from]))) <= 60) t
where s.ward_name <> 'ED';   -- the answers don't count time in A&E as a ward stay

with nights as (
    select cast(dateadd(day, value, '2023-04-01') as datetime2(0)) as midnight
    from (select top (1096) row_number() over (order by object_id) - 1 as value from sys.all_objects) s
),
mine as (
    select n.midnight, s.ward_id, count(*) as beds
    from core.ward_stay s
    join nights n on n.midnight >= s.stay_start and (n.midnight < s.stay_end or s.stay_end is null)
    where s.ward_kind <> 'location'
    group by n.midnight, s.ward_id
)
select @census = 100.0 * sum(case when m.beds = c.beds_occupied then 1 else 0 end) / count(*)
from answers.midnight_census c
left join mine m on m.midnight = convert(datetime2(0), c.census_date) and m.ward_id = c.ward_id;

select @found as real_stays_found_pct, @real as rebuilt_stays_that_are_real_pct, @census as census_counts_that_match_pct;
if @found < 98 or @real < 98 or @census < 98 throw 51000, 'Fewer ward stays match than expected.', 1;
go
