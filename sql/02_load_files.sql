-- Load everything as text. Dates get converted in 03 and 04.
use WardFlow;
go
drop table if exists staging.ed_attendances;
create table staging.ed_attendances (
    [uec_activity_identifier] varchar(60) null,
    [local_patient_identifier] varchar(60) null,
    [nhs_number] varchar(60) null,
    [nhs_number_status_indicator_code] varchar(60) null,
    [mrn] varchar(60) null,
    [site_of_treatment] varchar(60) null,
    [uec_activity_type] varchar(60) null,
    [arrival_mode] varchar(60) null,
    [attendance_category] varchar(60) null,
    [attendance_source] varchar(200) null,
    [activity_start_datetime] varchar(60) null,
    [initial_assessment_timestamp] varchar(60) null,
    [acuity] varchar(60) null,
    [chief_complaint] varchar(200) null,
    [chief_complaint_snomed] varchar(60) null,
    [seen_for_treatment_timestamp] varchar(60) null,
    [decided_to_admit_datetime] varchar(60) null,
    [tfc_decision_to_admit] varchar(60) null,
    [clinically_ready_to_proceed_timestamp] varchar(60) null,
    [discharge_status] varchar(200) null,
    [discharge_destination] varchar(200) null,
    [activity_end_timestamp] varchar(60) null
);
drop table if exists staging.ward_events;
create table staging.ward_events (
    [message_id] varchar(60) null,
    [event_type] varchar(60) null,
    [event_datetime] varchar(60) null,
    [recorded_datetime] varchar(60) null,
    [mrn] varchar(60) null,
    [visit_number] varchar(60) null,
    [site_code] varchar(60) null,
    [ward] varchar(60) null,
    [bed] varchar(60) null,
    [consultant_code] varchar(60) null,
    [specialty_code] varchar(60) null,
    [admission_method] varchar(60) null,
    [admission_source] varchar(60) null,
    [intended_management] varchar(60) null,
    [patient_class] varchar(60) null,
    [decision_to_admit_date] varchar(60) null,
    [discharge_method] varchar(60) null,
    [discharge_destination] varchar(200) null,
    [planned_discharge_pathway] varchar(60) null,
    [discharge_pathway] varchar(60) null,
    [discharge_ready_date] varchar(60) null,
    [prior_mrn] varchar(60) null
);
drop table if exists staging.patients;
create table staging.patients (
    [mrn] varchar(60) null,
    [nhs_number] varchar(60) null,
    [nhs_number_status] varchar(60) null,
    [sex] varchar(60) null,
    [dob] varchar(60) null,
    [ethnicity] varchar(60) null,
    [gp_practice] varchar(60) null,
    [postcode] varchar(60) null,
    [registered_datetime] varchar(60) null,
    [date_of_death] varchar(60) null
);
drop table if exists staging.wards;
create table staging.wards (
    [site_code] varchar(60) null,
    [ward_name] varchar(60) null,
    [tfc] varchar(60) null,
    [beds] varchar(60) null,
    [kind] varchar(60) null,
    [ward_id] varchar(60) null
);
drop table if exists staging.ward_names;
create table staging.ward_names (
    [raw] varchar(60) null,
    [ward_name] varchar(60) null,
    [ward_id] varchar(60) null,
    [site_code] varchar(60) null,
    [kind] varchar(60) null
);
drop table if exists answers.midnight_census;
create table answers.midnight_census (
    [census_date] varchar(60) null,
    [site_code] varchar(60) null,
    [ward] varchar(60) null,
    [ward_id] varchar(60) null,
    [beds_occupied] varchar(60) null
);
drop table if exists answers.known_errors;
create table answers.known_errors (
    [mess_id] varchar(200) null,
    [table] varchar(200) null,
    [row_key] varchar(200) null,
    [field] varchar(200) null,
    [original_value] varchar(200) null,
    [note] varchar(200) null,
    [mess_row] varchar(200) null
);
drop table if exists answers.stays;
create table answers.stays (
    [visit_number] varchar(60) null,
    [ward] varchar(60) null,
    [from] varchar(60) null,
    [to] varchar(60) null,
    [seq] varchar(60) null,
    [site_code] varchar(60) null
);
drop table if exists answers.spells;
create table answers.spells (
    [visit_number] varchar(60) null,
    [mrn] varchar(60) null,
    [admit] varchar(60) null,
    [discharge] varchar(60) null,
    [admission_method] varchar(60) null,
    [patient_class] varchar(60) null,
    [specialty_first] varchar(60) null,
    [specialty_last] varchar(60) null,
    [site_code] varchar(60) null,
    [los] varchar(60) null,
    [died] varchar(60) null,
    [day_case] varchar(60) null,
    [endoscopy] varchar(60) null,
    [n_episodes] varchar(60) null,
    [origin] varchar(60) null,
    [uec_activity_identifier] varchar(60) null,
    [referral_id] varchar(60) null,
    [open_at_end] varchar(60) null,
    [planned_discharge_pathway] varchar(60) null,
    [discharge_pathway] varchar(60) null,
    [discharge_ready_date] varchar(60) null,
    [cancelled] varchar(60) null
);
go
bulk insert staging.ed_attendances from N'$(DataFolder)/layer1/ed_attendances.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert staging.ward_events from N'$(DataFolder)/layer1/pas_adt_events.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert staging.patients from N'$(DataFolder)/layer1/pas_patients.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert staging.wards from N'$(DataFolder)/reference/wards.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert staging.ward_names from N'$(DataFolder)/derived/ref_ward_names.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert answers.midnight_census from N'$(DataFolder)/aggregate/midnight_census.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert answers.known_errors from N'$(DataFolder)/answers/mess_log.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert answers.stays from N'$(DataFolder)/answers/truth/stays.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
bulk insert answers.spells from N'$(DataFolder)/answers/truth/spells.csv'
    with (format = 'CSV', firstrow = 2, rowterminator = '0x0a', tablock);
go
