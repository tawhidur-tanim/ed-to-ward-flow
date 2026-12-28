# Data dictionary

The data is synthetic.

## Source messages

| Code | Meaning | How it is used |
|---|---|---|
| A01 | Admission | Starts the first ward stay |
| A02 | Transfer | Ends one stay and starts the next |
| A03 | Discharge | Ends the last stay |
| A04, A08 | Registration, details updated | Only used to see when a visit was last active |
| A11 | Admission cancelled | Removes the admission and transfers recorded before it |
| A13 | Discharge cancelled | Removes the discharge recorded before it |
| A40 | Two records merged | Moves everything to the record that was kept |

## Tables

### `core.patient_record`

One row per hospital number, with the number the patient ended up with after any merges.

### `core.ward_stay`

One row per stay on one ward.

| Column | Meaning |
|---|---|
| `visit_number`, `stay_number` | The hospital visit, and the order of stays within it |
| `ward_id`, `ward_name` | The ward after different spellings are matched to one name |
| `ward_kind` | bed, critical, escalation, daycase, or location (A&E and the discharge lounge, which have no beds) |
| `stay_start`, `stay_end` | Arrival on and departure from the ward. `stay_end` is empty if the patient is still there |
| `end_estimated` | 1 if no discharge message was sent and the end is a day after the last message (200 stays) |

### `core.ed_attendance`

One row per A&E attendance. `visit_number` matches `ward_stay.visit_number`, and both tables use the patient number left after merges.

| Column | Meaning |
|---|---|
| `department_type` | Type 1 is major A&E (adults and children). Type 3 is urgent treatment |
| `decision_to_admit` | When staff decided the patient needed a bed. Empty if not admitted |
| `recorded_departure` | Departure time in the A&E system |
| `ward_arrival` | First arrival on a ward, not counting A&E or the discharge lounge, from the ward messages |
| `departure` | The later of the two times above. All corrected figures use this |

### `report.monthly_return`

One row per month and site, using the corrected times. A month is `ready` when no blocking check in `report.return_check` fails, and `blocked` otherwise.

The return follows NHS England's rules more closely than the measures below:

- It counts each attendance in the month the patient left. The figures in the README use the month they arrived.
- It counts four hours in seconds. The figures in the README use whole minutes.
- It leaves out 7 patients who left after 31 March 2026, because April isn't a full month. Anyone with no departure time would be left out too, but there are none.

The wait for a bed starts at the decision to admit. NHS England starts it when treatment in A&E ends, if that is later. The source has a clinically ready to proceed time, which may be close to that and is usually after the decision, but this project doesn't use it.

## Measures

| Measure | Definition |
|---|---|
| Within four hours | Arrival to departure of 240 minutes or less, in whole minutes |
| 12 hours from arrival | More than 12 hours between arrival and departure, all patients |
| 12 hours from decision | More than 12 hours between the decision to admit and departure, admitted patients only |
| Hours waited for a bed | Decision to admit to arrival on a ward, in whole minutes |

Four-hour waits are counted in whole minutes and 12-hour waits in seconds. In seconds, the major A&E four-hour figures would be 68.1% as recorded and 59.9% corrected.

The bed waits by ward and hour cover 6,927 of the 7,095 patients admitted from the major A&E. They leave out 137 who couldn't be matched to a ward visit and 31 who reached the ward at or before the decision to admit.
