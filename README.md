# From A&E to the ward

A&E records sometimes say a patient has left when they are still waiting for a bed. This project checks the A&E records against ward records in SQL Server, corrects the departure times and shows the difference in a Power BI report.

The data is synthetic. There are no real patients or hospitals in it.

![Power BI page comparing recorded and corrected A&E waits](docs/power-bi.jpg)

## What I found

As recorded, 68.3% of patients at the major A&E left within four hours. With the departure times corrected, it is 60.0%. Waits of more than 12 hours after the decision to admit go from 334 to 829. Counted from arrival instead, they go from 668 to 1,505.

There was no clear difference between wards. AMU 1, AMU 2 and SAU take most of the admitted patients, and 11% to 12% of them waited more than 12 hours for a bed. The hour of the day made no clear difference either. January was the worst month in all three winters, when 18% to 22% waited that long.

## How it works

```mermaid
flowchart LR
    A["A&E records"] --> C[Match each admitted patient to a ward visit]
    B["139,000 ward messages"] --> D[Ward stays]
    D --> C
    C --> E[Corrected departure times]
    E --> F[Power BI report]
    E --> G[Practice monthly return]
```

The ward system sends a message each time a patient is admitted, moved or discharged. The SQL turns 139,000 of these into one row for each stay on a ward. It removes cancelled messages, joins records that belong to the same patient, and ignores moves that were put right within five minutes.

Each admitted patient is then matched to the ward visit that started closest to the decision to admit them, from an hour before to 48 hours after. If they reached the ward after their recorded A&E departure, the ward time is used instead.

There is also a practice version of the monthly A&E return. A month is blocked if, for example, there are more waits over four hours than attendances, or the total doesn't match the records. Smaller problems only give a warning. It is not a real submission.

### Tables

```mermaid
erDiagram
    patient_record ||--o{ ward_stay : "patient_mrn"
    patient_record ||--o{ ed_attendance : "patient_mrn"
    ed_attendance |o--o{ ward_stay : "visit_number"
```

| Table | One row for each | Holds |
|---|---|---|
| `core.patient_record` | hospital number | The number the patient ended up with after any merged records |
| `core.ward_stay` | stay on one ward | When the patient arrived and left |
| `core.ed_attendance` | A&E visit | Arrival, decision to admit, recorded departure and corrected departure |
| `report.monthly_return` | month and site | The practice return, and whether it is ready or blocked |

The [data dictionary](docs/data-dictionary.md) explains the columns, message codes and measures.

### Power BI model

The report has two main tables. `A&E Waits` has a row for each month, once as recorded and once corrected, and `Bed Waits` has a row for each admitted patient who reached a ward after the decision to admit. Both are linked to `Month`, and `A&E Waits` is also linked to `Version`, which separates the recorded figures from the corrected ones.

## How I checked it

The data set comes with the true answers. Only the scripts in `tests/` use them.

| Check | Result |
|---|---|
| Real ward stays found | 98.4% |
| Midnight bed counts that match | 99.0% |
| Wrong departure times fixed to within a minute | 4,180 of 4,414 |
| Four-hour figure with those departures put right | 60.1%, against 60.0% here |

The tests stop with an error if the results get worse than expected.

My `ed-data-quality-report` project uses the same data. It scores data quality rules against the true answers, and also gets 60.1% with the true departure times.

## Notes on the data

- Across both A&E departments, 614 other departures were recorded just inside four hours. Ward records can't correct those, so the real four-hour figure is lower.
- 140 admitted patients couldn't be matched to a ward visit, so they keep their recorded time.
- 200 ward stays have no discharge message. I set their end to a day after the last message.
- The list that matches ward spellings to one name came with the data.

## Run it

You need SQL Server 2019 or later and `sqlcmd`. SQL Server must be able to read the project folder. The download is about 70 MB.

```powershell
powershell -ExecutionPolicy Bypass -File get-data.ps1
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It connects to `localhost` with your Windows login. For another server, add `-Server <name>`.

### Open the Power BI report

1. Open `power-bi/WardFlow.pbip` in Power BI Desktop and choose **Refresh**.
2. If it asks how to sign in, choose Windows. A local SQL Server without a trusted certificate also brings up a message about encryption.
3. For a server other than `localhost`, change the `Server` parameter under **Transform data > Edit parameters**.

## Data source

The data is [synthetic-hospital-data](https://github.com/ThomUK/synthetic-hospital-data) by Tom Smith, shared under the MIT licence (see `THIRD_PARTY_NOTICES.txt`).
