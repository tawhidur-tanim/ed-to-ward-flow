# Data dictionary

The data is synthetic. No real patients or hospitals are included.

## Source messages

| Code | Meaning | How it is used |
|---|---|---|
| A01 | Admission | Starts the first ward stay |
| A02 | Transfer | Ends one stay and starts the next |
| A03 | Discharge | Ends the last stay |
| A04 | Registration | Only used to see when a visit was last active |
| A08 | Details updated | Only used to see when a visit was last active |
| A11 | Admission cancelled | Removes the admission and transfers recorded before it |
| A13 | Discharge cancelled | Removes the discharge recorded before it |
| A40 | Two records merged | Moves everything to the record that was kept |

## Tables

**`core.patient_record`**: one row per hospital number, with the number the patient ended up with after any merges.

**`core.ward_stay`**: one row per stay on one ward.

| Column | Meaning |
|---|---|
| `visit_number`, `stay_number` | The hospital visit, and the order of stays within it |
| `ward_id`, `ward_name` | The ward after different spellings are matched to one name |
| `ward_kind` | bed, critical, escalation, daycase, or location (A&E and the discharge lounge, which have no beds) |
| `stay_start`, `stay_end` | Arrival on and departure from the ward. `stay_end` is empty if the patient is still there |
| `end_estimated` | 1 if no discharge message was sent and the end is a day after the last message |

**`core.ed_attendance`**: one row per A&E attendance.

| Column | Meaning |
|---|---|
| `department_type` | Type 1 is major A&E (adults and children). Type 3 is urgent treatment |
| `decision_to_admit` | When staff decided the patient needed a bed. Empty if not admitted |
| `recorded_departure` | Departure time in the A&E system |
| `ward_arrival` | First arrival on a ward other than A&E, from the ward messages |
| `departure` | The later of the two times above. All corrected figures use this |

## Measures

| Measure | Definition |
|---|---|
| Within four hours | Arrival to departure of 240 minutes or less, in whole minutes |
| 12 hours from arrival | More than 12 hours between arrival and departure, all patients |
| 12 hours from decision | More than 12 hours between the decision to admit and departure, admitted patients only |
| Hours waited for a bed | Decision to admit to arrival on a ward, in whole minutes |

The four-hour figures count whole minutes, so a wait up to 59 seconds over can still pass. The two 12-hour counts use seconds. Counted in seconds, the major A&E four-hour figures would be 68.1% as recorded and 59.9% corrected, instead of 68.3% and 60.0%.

The bed waits by ward and hour cover 6,927 of the 7,095 patients admitted from the major A&E. They leave out 137 who couldn't be matched to a ward visit and 31 who reached the ward at or before the decision to admit. The other measures include everyone.

`report.monthly_return` uses the same definitions. A month is `ready` when no blocking check in `report.return_check` fails, and `blocked` otherwise.
