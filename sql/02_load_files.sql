-- Everything loads as text first. Dates are converted when the core tables are built.
USE WardFlow;
GO
DROP TABLE IF EXISTS staging.ed_attendances;
CREATE TABLE staging.ed_attendances (
    [uec_activity_identifier] VARCHAR(60) NULL,
    [local_patient_identifier] VARCHAR(60) NULL,
    [nhs_number] VARCHAR(60) NULL,
    [nhs_number_status_indicator_code] VARCHAR(60) NULL,
    [mrn] VARCHAR(60) NULL,
    [site_of_treatment] VARCHAR(60) NULL,
    [uec_activity_type] VARCHAR(60) NULL,
    [arrival_mode] VARCHAR(60) NULL,
    [attendance_category] VARCHAR(60) NULL,
    [attendance_source] VARCHAR(200) NULL,
    [activity_start_datetime] VARCHAR(60) NULL,
    [initial_assessment_timestamp] VARCHAR(60) NULL,
    [acuity] VARCHAR(60) NULL,
    [chief_complaint] VARCHAR(200) NULL,
    [chief_complaint_snomed] VARCHAR(60) NULL,
    [seen_for_treatment_timestamp] VARCHAR(60) NULL,
    [decided_to_admit_datetime] VARCHAR(60) NULL,
    [tfc_decision_to_admit] VARCHAR(60) NULL,
    [clinically_ready_to_proceed_timestamp] VARCHAR(60) NULL,
    [discharge_status] VARCHAR(200) NULL,
    [discharge_destination] VARCHAR(200) NULL,
    [activity_end_timestamp] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS staging.ward_events;
CREATE TABLE staging.ward_events (
    [message_id] VARCHAR(60) NULL,
    [event_type] VARCHAR(60) NULL,
    [event_datetime] VARCHAR(60) NULL,
    [recorded_datetime] VARCHAR(60) NULL,
    [mrn] VARCHAR(60) NULL,
    [visit_number] VARCHAR(60) NULL,
    [site_code] VARCHAR(60) NULL,
    [ward] VARCHAR(60) NULL,
    [bed] VARCHAR(60) NULL,
    [consultant_code] VARCHAR(60) NULL,
    [specialty_code] VARCHAR(60) NULL,
    [admission_method] VARCHAR(60) NULL,
    [admission_source] VARCHAR(60) NULL,
    [intended_management] VARCHAR(60) NULL,
    [patient_class] VARCHAR(60) NULL,
    [decision_to_admit_date] VARCHAR(60) NULL,
    [discharge_method] VARCHAR(60) NULL,
    [discharge_destination] VARCHAR(200) NULL,
    [planned_discharge_pathway] VARCHAR(60) NULL,
    [discharge_pathway] VARCHAR(60) NULL,
    [discharge_ready_date] VARCHAR(60) NULL,
    [prior_mrn] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS staging.patients;
CREATE TABLE staging.patients (
    [mrn] VARCHAR(60) NULL,
    [nhs_number] VARCHAR(60) NULL,
    [nhs_number_status] VARCHAR(60) NULL,
    [sex] VARCHAR(60) NULL,
    [dob] VARCHAR(60) NULL,
    [ethnicity] VARCHAR(60) NULL,
    [gp_practice] VARCHAR(60) NULL,
    [postcode] VARCHAR(60) NULL,
    [registered_datetime] VARCHAR(60) NULL,
    [date_of_death] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS staging.wards;
CREATE TABLE staging.wards (
    [site_code] VARCHAR(60) NULL,
    [ward_name] VARCHAR(60) NULL,
    [tfc] VARCHAR(60) NULL,
    [beds] VARCHAR(60) NULL,
    [kind] VARCHAR(60) NULL,
    [ward_id] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS staging.ward_names;
CREATE TABLE staging.ward_names (
    [raw] VARCHAR(60) NULL,
    [ward_name] VARCHAR(60) NULL,
    [ward_id] VARCHAR(60) NULL,
    [site_code] VARCHAR(60) NULL,
    [kind] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS answers.midnight_census;
CREATE TABLE answers.midnight_census (
    [census_date] VARCHAR(60) NULL,
    [site_code] VARCHAR(60) NULL,
    [ward] VARCHAR(60) NULL,
    [ward_id] VARCHAR(60) NULL,
    [beds_occupied] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS answers.known_errors;
CREATE TABLE answers.known_errors (
    [mess_id] VARCHAR(200) NULL,
    [table] VARCHAR(200) NULL,
    [row_key] VARCHAR(200) NULL,
    [field] VARCHAR(200) NULL,
    [original_value] VARCHAR(200) NULL,
    [note] VARCHAR(200) NULL,
    [mess_row] VARCHAR(200) NULL
);
DROP TABLE IF EXISTS answers.stays;
CREATE TABLE answers.stays (
    [visit_number] VARCHAR(60) NULL,
    [ward] VARCHAR(60) NULL,
    [from] VARCHAR(60) NULL,
    [to] VARCHAR(60) NULL,
    [seq] VARCHAR(60) NULL,
    [site_code] VARCHAR(60) NULL
);
DROP TABLE IF EXISTS answers.spells;
CREATE TABLE answers.spells (
    [visit_number] VARCHAR(60) NULL,
    [mrn] VARCHAR(60) NULL,
    [admit] VARCHAR(60) NULL,
    [discharge] VARCHAR(60) NULL,
    [admission_method] VARCHAR(60) NULL,
    [patient_class] VARCHAR(60) NULL,
    [specialty_first] VARCHAR(60) NULL,
    [specialty_last] VARCHAR(60) NULL,
    [site_code] VARCHAR(60) NULL,
    [los] VARCHAR(60) NULL,
    [died] VARCHAR(60) NULL,
    [day_case] VARCHAR(60) NULL,
    [endoscopy] VARCHAR(60) NULL,
    [n_episodes] VARCHAR(60) NULL,
    [origin] VARCHAR(60) NULL,
    [uec_activity_identifier] VARCHAR(60) NULL,
    [referral_id] VARCHAR(60) NULL,
    [open_at_end] VARCHAR(60) NULL,
    [planned_discharge_pathway] VARCHAR(60) NULL,
    [discharge_pathway] VARCHAR(60) NULL,
    [discharge_ready_date] VARCHAR(60) NULL,
    [cancelled] VARCHAR(60) NULL
);
GO
BULK INSERT staging.ed_attendances FROM '$(DataFolder)/layer1/ed_attendances.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT staging.ward_events FROM '$(DataFolder)/layer1/pas_adt_events.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT staging.patients FROM '$(DataFolder)/layer1/pas_patients.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT staging.wards FROM '$(DataFolder)/reference/wards.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT staging.ward_names FROM '$(DataFolder)/derived/ref_ward_names.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT answers.midnight_census FROM '$(DataFolder)/aggregate/midnight_census.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT answers.known_errors FROM '$(DataFolder)/answers/mess_log.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT answers.stays FROM '$(DataFolder)/answers/truth/stays.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
BULK INSERT answers.spells FROM '$(DataFolder)/answers/truth/spells.csv' WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0a', TABLOCK);
GO
