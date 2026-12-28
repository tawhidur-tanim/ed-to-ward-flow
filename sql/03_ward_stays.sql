-- One row per ward stay, built from the ward messages.
-- A01 admission, A02 transfer, A03 discharge, A11 admission cancelled, A13 discharge cancelled, A40 records merged.
use WardFlow;
go
drop table if exists core.ward_stay, core.patient_record;
go
-- A merged record can be merged again, so follow the chain (up to 5 merges) to the last number.
with merges as (
    select prior_mrn, mrn, 1 as step from staging.ward_events where event_type = 'A40'
    union all
    select m.prior_mrn, e.mrn, m.step + 1
    from merges m join staging.ward_events e on e.event_type = 'A40' and e.prior_mrn = m.mrn
    where m.step < 5
),
final as (
    select prior_mrn, mrn, row_number() over (partition by prior_mrn order by step desc) as n from merges
)
select p.mrn as recorded_mrn, isnull(f.mrn, p.mrn) as patient_mrn,
       cast(replace(replace(p.nhs_number, 'fake_', ''), ' ', '') as varchar(20)) as nhs_number
into core.patient_record
from staging.patients p left join final f on f.prior_mrn = p.mrn and f.n = 1;

alter table core.patient_record alter column recorded_mrn varchar(60) not null;
alter table core.patient_record add constraint pk_patient_record primary key (recorded_mrn);
create index ix_patient_nhs_number on core.patient_record (nhs_number) include (patient_mrn);
go
create table core.ward_stay (
    visit_number   varchar(12)  not null,
    stay_number    smallint     not null,
    patient_mrn    varchar(10)  not null,
    site_code      varchar(5)   not null,
    ward_id        varchar(10)  not null,
    ward_name      varchar(60)  not null,
    ward_kind      varchar(20)  not null,
    stay_start     datetime2(0) not null,
    stay_end       datetime2(0) null,
    end_estimated  bit          not null constraint df_end_estimated default 0,
    constraint pk_ward_stay primary key (visit_number, stay_number),
    constraint ck_stay_dates check (stay_end >= stay_start)
);
go
with events as (
    select visit_number, event_type, mrn, site_code, ward,
           convert(datetime2(0), event_datetime) as event_time,
           convert(datetime2(0), recorded_datetime) as recorded_time
    from staging.ward_events
    where event_type in ('A01', 'A02', 'A03', 'A11', 'A13')
),
-- A11 cancels admissions and transfers entered before it, A13 cancels discharges (by recorded_time).
live as (
    select e.*
    from events e
    where e.event_type in ('A01', 'A02', 'A03')
      and not exists (
          select 1 from events c
          where c.visit_number = e.visit_number and c.recorded_time >= e.recorded_time
            and ((c.event_type = 'A11' and e.event_type in ('A01', 'A02')) or (c.event_type = 'A13' and e.event_type = 'A03'))
      )
),
-- Some spellings are listed twice, once with a space on the end. SQL Server sees those as equal, so keep one.
ward_names as (
    select distinct trim(raw) collate Latin1_General_BIN2 as raw, ward_id, ward_name, kind, site_code from staging.ward_names
),
arrivals as (
    select e.visit_number, e.mrn, w.ward_id, w.ward_name, w.kind, w.site_code, e.event_time, e.event_type, e.recorded_time,
           lead(e.event_time) over (partition by e.visit_number order by e.event_time, e.event_type, e.recorded_time) as next_arrival
    from live e
    join ward_names w on w.raw = e.ward collate Latin1_General_BIN2
    where e.event_type in ('A01', 'A02')
),
-- If the next move came within five minutes, assume the first one was a mistake and drop it.
moves as (
    select *, lag(ward_id) over (partition by visit_number order by event_time, event_type, recorded_time) as previous_ward
    from arrivals
    where next_arrival is null or datediff(second, event_time, next_arrival) > 300
),
discharges as (
    select visit_number, max(event_time) as discharged from live where event_type = 'A03' group by visit_number
),
stays as (
    select m.*, d.discharged,
           lead(m.event_time) over (partition by m.visit_number order by m.event_time, m.recorded_time) as next_move,
           row_number() over (partition by m.visit_number order by m.event_time, m.recorded_time) as stay_number
    from moves m left join discharges d on d.visit_number = m.visit_number
    where m.previous_ward is null or m.previous_ward <> m.ward_id
)
insert core.ward_stay (visit_number, stay_number, patient_mrn, site_code, ward_id, ward_name, ward_kind, stay_start, stay_end)
select s.visit_number, s.stay_number, p.patient_mrn, s.site_code, s.ward_id, s.ward_name, s.kind,
       s.event_time, isnull(s.next_move, s.discharged)
from stays s join core.patient_record p on p.recorded_mrn = s.mrn;

create index ix_stay_patient on core.ward_stay (patient_mrn, stay_start) include (ward_kind, ward_name, stay_end);
go
-- Some discharge messages are missing. If the visit looks finished, end the stay a day after its last message and flag it.
with last_message as (
    select visit_number, max(convert(datetime2(0), event_datetime)) as last_seen from staging.ward_events group by visit_number
)
update s
set stay_end = dateadd(day, 1, l.last_seen), end_estimated = 1
from core.ward_stay s
join last_message l on l.visit_number = s.visit_number
where s.stay_end is null
  and (l.last_seen < dateadd(day, -28, (select max(last_seen) from last_message))
       or exists (select 1 from core.ward_stay later where later.patient_mrn = s.patient_mrn and later.stay_start > s.stay_start));
go
select count(*) as stays, count(distinct visit_number) as visits,
       sum(case when stay_end is null then 1 else 0 end) as open_stays, sum(cast(end_estimated as int)) as estimated_ends
from core.ward_stay;
go
