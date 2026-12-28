-- Practice monthly A&E return, using the corrected times.
-- NHS England counts each attendance in the month the patient left. Anyone with no departure yet is left out.
-- Only 'block' checks stop a month being ready.
use WardFlow;
go
drop table if exists report.return_check, report.monthly_return;
go
create table report.monthly_return (
    month_start               date not null,
    site_code                 varchar(5) not null,
    attendances_type1         int not null,
    attendances_type3         int not null,
    over_4h_type1             int not null,
    over_4h_type3             int not null,
    waits_4_to_12h            int not null,   -- both from the decision to admit
    waits_over_12h            int not null,
    admissions_type1          int not null,
    admissions_type3          int not null,
    status                    varchar(10) not null constraint df_return_status default 'draft',
    constraint pk_monthly_return primary key (month_start, site_code)
);
create table report.return_check (
    month_start  date not null,
    site_code    varchar(5) not null,
    check_name   varchar(60) not null,
    severity     varchar(7) not null,   -- block or warning
    detail       varchar(200) not null,
    constraint pk_return_check primary key (month_start, site_code, check_name)
);
go
create or alter procedure report.check_return @month date
as
begin
    set nocount, xact_abort on;
    begin transaction;
    delete report.return_check where month_start = @month;

    if not exists (select 1 from report.monthly_return where month_start = @month)
        insert report.return_check values (@month, 'RZ901', 'no data for the month', 'block', 'No attendances were found');

    insert report.return_check
    select r.month_start, r.site_code, c.check_name, c.severity, c.detail
    from report.monthly_return r
    outer apply (
        select avg(1.0 * (p.attendances_type1 + p.attendances_type3)) as usual from report.monthly_return p
        where p.site_code = r.site_code
          and p.month_start between dateadd(month, -6, r.month_start) and dateadd(month, -1, r.month_start)
        having count(*) = 6
    ) h
    cross apply (
        select count(*) as total, sum(case when departure < arrival then 1 else 0 end) as backwards,
               sum(case when decision_to_admit is not null and visit_number is null then 1 else 0 end) as unmatched,
               sum(case when decision_to_admit is not null then 1 else 0 end) as admitted
        from core.ed_attendance
        where departure >= r.month_start and departure < dateadd(month, 1, r.month_start)
    ) s
    cross apply (values
        ('waits over 4 hours exceed attendances', 'block',
            concat(r.over_4h_type1, ' of ', r.attendances_type1, ' and ', r.over_4h_type3, ' of ', r.attendances_type3),
            case when r.over_4h_type1 > r.attendances_type1 or r.over_4h_type3 > r.attendances_type3 then 1 else 0 end),
        ('waits for a bed exceed admissions', 'block',
            concat(r.waits_4_to_12h + r.waits_over_12h, ' waits, ', r.admissions_type1 + r.admissions_type3, ' admissions'),
            case when r.waits_4_to_12h + r.waits_over_12h > r.admissions_type1 + r.admissions_type3 then 1 else 0 end),
        ('return does not match the records', 'block',
            concat(r.attendances_type1 + r.attendances_type3, ' in the return, ', s.total, ' records'),
            case when r.attendances_type1 + r.attendances_type3 <> s.total then 1 else 0 end),
        ('departure before arrival', 'block', concat(s.backwards, ' records'), case when s.backwards > 0 then 1 else 0 end),
        ('attendances far from the last six months', 'warning',
            concat(r.attendances_type1 + r.attendances_type3, ' against a usual ', cast(h.usual as int)),
            case when abs(r.attendances_type1 + r.attendances_type3 - h.usual) > 0.15 * h.usual then 1 else 0 end),
        ('admitted patients with no ward visit', 'warning',
            concat(s.unmatched, ' of ', s.admitted, ' have only the A&E departure time'),
            case when s.unmatched > 0.03 * s.admitted then 1 else 0 end)
    ) c (check_name, severity, detail, failed)
    where r.month_start = @month and c.failed = 1;

    update r
    set status = case when exists (
            select 1 from report.return_check c
            where c.month_start = r.month_start and c.site_code = r.site_code and c.severity = 'block'
        ) then 'blocked' else 'ready' end
    from report.monthly_return r where r.month_start = @month;
    commit;
end
go
create or alter procedure report.build_return @month date
as
begin
    set nocount, xact_abort on;
    begin transaction;
    delete report.monthly_return where month_start = @month;

    insert report.monthly_return (month_start, site_code, attendances_type1, attendances_type3, over_4h_type1, over_4h_type3,
                                  waits_4_to_12h, waits_over_12h, admissions_type1, admissions_type3)
    select @month, 'RZ901',
           sum(case when department_type = 'Type 1' then 1 else 0 end),
           sum(case when department_type = 'Type 3' then 1 else 0 end),
           sum(case when department_type = 'Type 1' and datediff(second, arrival, departure) > 14400 then 1 else 0 end),
           sum(case when department_type = 'Type 3' and datediff(second, arrival, departure) > 14400 then 1 else 0 end),
           sum(case when datediff(second, decision_to_admit, departure) between 14401 and 43200 then 1 else 0 end),
           sum(case when datediff(second, decision_to_admit, departure) > 43200 then 1 else 0 end),
           sum(case when department_type = 'Type 1' and decision_to_admit is not null then 1 else 0 end),
           sum(case when department_type = 'Type 3' and decision_to_admit is not null then 1 else 0 end)
    from core.ed_attendance
    where departure >= @month and departure < dateadd(month, 1, @month)
    having count(*) > 0;
    commit;

    exec report.check_return @month;
end
go
declare @month date = '2023-04-01';
while @month <= '2026-03-01'
begin
    exec report.build_return @month;
    set @month = dateadd(month, 1, @month);
end

select status, count(*) as months from report.monthly_return group by status;
select month_start, check_name, severity, detail from report.return_check order by month_start;
select top 6 * from report.monthly_return order by month_start desc;
go
