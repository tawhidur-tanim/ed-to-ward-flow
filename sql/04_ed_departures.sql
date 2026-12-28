-- A&E records were often closed when the admission was typed in, so use the ward arrival if it's later.
use WardFlow;
go
drop table if exists core.ed_attendance;
go
create table core.ed_attendance (
    attendance_id        varchar(12)  not null constraint pk_ed_attendance primary key,
    patient_mrn          varchar(10)  null,
    department_type      char(6)      not null,
    attendance_category  char(1)      null,
    arrival              datetime2(0) not null,
    decision_to_admit    datetime2(0) null,
    recorded_departure   datetime2(0) not null,
    visit_number         varchar(12)  null,
    first_ward           varchar(60)  null,
    ward_arrival         datetime2(0) null,
    -- The ward record may have been opened early, so ignore an arrival before the recorded departure.
    departure as case when ward_arrival > recorded_departure then ward_arrival else recorded_departure end persisted
);
go
insert core.ed_attendance (attendance_id, patient_mrn, department_type, attendance_category, arrival, decision_to_admit, recorded_departure)
select e.uec_activity_identifier, coalesce(m.patient_mrn, n.patient_mrn),
       case when e.uec_activity_type = 'UTC' then 'Type 3' else 'Type 1' end, e.attendance_category,
       e.activity_start_datetime, e.decided_to_admit_datetime, e.activity_end_timestamp
from staging.ed_attendances e
left join core.patient_record m on m.recorded_mrn = e.mrn
-- No hospital number, so try the NHS number. Skip it if more than one patient has it.
outer apply (
    select min(r.patient_mrn) as patient_mrn from core.patient_record r
    where e.mrn is null and r.nhs_number = cast(replace(replace(e.nhs_number, 'fake_', ''), ' ', '') as varchar(20))
    having count(distinct r.patient_mrn) = 1
) n;

create index ix_ed_patient on core.ed_attendance (patient_mrn, decision_to_admit) where decision_to_admit is not null;
go
-- Match each admission to the ward visit that started closest to the decision to admit.
-- attendance_choice stops two attendances using the same visit.
with visits as (
    select visit_number, patient_mrn, min(stay_start) as visit_start,
           min(case when ward_kind <> 'location' then stay_start end) as ward_arrival
    from core.ward_stay group by visit_number, patient_mrn
),
candidates as (
    select e.attendance_id, v.visit_number, v.ward_arrival,
           row_number() over (partition by e.attendance_id order by abs(datediff(second, e.decision_to_admit, v.visit_start))) as visit_choice,
           row_number() over (partition by v.visit_number order by abs(datediff(second, e.decision_to_admit, v.visit_start))) as attendance_choice
    from core.ed_attendance e
    join visits v on v.patient_mrn = e.patient_mrn
                 and v.visit_start between dateadd(hour, -1, e.decision_to_admit) and dateadd(hour, 48, e.decision_to_admit)
    where e.decision_to_admit is not null
)
update e
set visit_number = c.visit_number, ward_arrival = c.ward_arrival, first_ward = s.ward_name
from core.ed_attendance e
join candidates c on c.attendance_id = e.attendance_id and c.visit_choice = 1 and c.attendance_choice = 1
outer apply (
    select top 1 w.ward_name from core.ward_stay w
    where w.visit_number = c.visit_number and w.ward_kind <> 'location' order by w.stay_start
) s;
go
select count(*) as admitted, count(visit_number) as matched_to_a_ward_visit,
       sum(case when departure > recorded_departure then 1 else 0 end) as departure_moved_later,
       sum(case when datediff(minute, recorded_departure, departure) > 15 then 1 else 0 end) as moved_by_over_15_minutes
from core.ed_attendance where decision_to_admit is not null;
go
