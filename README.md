# From A&E to the ward

How long do admitted patients really wait in A&E, and which 12-hour measure hides it? This rebuilds ward stays from hospital messages in SQL Server and uses them to correct A&E departure times.

The data is synthetic. No real patients or hospitals are included.

![Report](docs/report.png)

## Findings

| Major A&E, April 2023 to March 2026 | As recorded | Corrected |
|---|---|---|
| Left within four hours | 68.3% | 60.0% |
| More than 12 hours from arrival | 668 | 1,505 |
| More than 12 hours from the decision to admit | 334 | 829 |

- **Many records were closed too early.** The departure time was filled in when the admission was typed, while the patient was still waiting for a bed.
- **The choice of 12-hour measure matters.** Counting from arrival finds nearly twice as many long waits as counting from the decision to admit.
- **Three assessment units hold most of the 12-hour waits for a bed.** AMU 1, AMU 2 and SAU have 86% of them, counting wards with 50 or more patients. The hour of the decision made no clear difference.

## How it works

1. **Ward stays.** 139,000 admission, transfer and discharge messages become one row per ward stay. Cancelled messages are removed, merged patient records are joined, and moves put right within five minutes are ignored.
2. **Matching.** Each admitted patient is paired with the ward visit that started closest to the decision to admit. Each visit is used once.
3. **Corrected departure.** If the patient reached a ward after the recorded departure, the ward arrival is used.
4. **Monthly return.** A practice version of the monthly A&E return. A month is blocked if breaches exceed attendances, the total doesn't match the records, or there is no data. It is not a real submission.

[Data dictionary](docs/data-dictionary.md) · [Excel report](waiting-times-report.xlsx)

## Checks

The data set comes with the true answers. Only the scripts in `tests/` use them.

| Check | Result |
|---|---|
| Real ward stays found | 98.4% |
| Midnight bed counts that match | 99.0% |
| Wrong departure times fixed to within a minute | 4,180 of 4,414 |
| Four-hour figure with those departures put right | 60.1%, against 60.0% here |

## Limits

- 614 other departures were recorded just inside four hours. Ward records can't correct those, so the real four-hour figure is lower still.
- 140 admitted patients couldn't be matched to a ward visit and keep their recorded time.
- 200 stays have no discharge message. Their end is estimated as a day after the last message.
- The list that matches ward spellings to one name comes with the data set.

## Run it

You need SQL Server 2019 or later and `sqlcmd`. SQL Server must be able to read the project folder. The download is about 70 MB.

```powershell
powershell -ExecutionPolicy Bypass -File get-data.ps1
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It connects to `localhost` with your Windows login. For another server, add `-Server <name>`.

The tests stop with an error if the results are worse than expected.

## Data

[ThomUK/synthetic-hospital-data](https://github.com/ThomUK/synthetic-hospital-data) by Tom Smith, MIT licence (see `THIRD_PARTY_NOTICES.txt`).
