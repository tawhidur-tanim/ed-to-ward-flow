# From A&E to the ward

A&E records sometimes say a patient has left when they are still waiting for a bed. This project corrects the departure times from ward records in SQL Server and compares the waiting times in Power BI. The data is synthetic and covers April 2023 to March 2026.

![Power BI page comparing recorded and corrected A&E waits](docs/power-bi.jpg)

At the major A&E, 68.3% of patients left within four hours as recorded, and 60.0% once corrected. Waits of more than 12 hours after the decision to admit go from 334 to 829.

January was the worst month for bed waits each winter, with 18% to 22% of admitted patients waiting more than 12 hours. There was no clear difference by ward or hour of the day.

## How it works

The SQL turns 139,000 ward messages into one row per ward stay. Cancelled messages are dropped, merged patient records are joined, and a move is ignored if another follows within five minutes.

Each admitted patient is matched to the ward visit that started closest to the decision to admit, from an hour before to 48 hours after. If they reached the ward after their recorded departure, the ward time is used. The corrected times also feed a practice monthly A&E return, which is blocked if it fails its checks.

Columns and measures are in the [data dictionary](docs/data-dictionary.md).

## Checks

The data comes with the true answers, which only the scripts in `tests/` use. The SQL finds 98.4% of the true ward stays and 99.0% of the midnight bed counts match. Of 4,414 wrong departure times, 4,180 are fixed to within a minute. With all of them fixed, the major A&E four-hour figure would be 60.1%.

- 614 other departures, across both A&E departments, are wrongly recorded just inside four hours. Ward records can't fix those, so the true figure is lower.
- 140 admitted patients weren't matched and keep their recorded time. 59 of them reached a ward more than 48 hours after the decision, which the matching doesn't look for, so 829 is a little low. The true number is 857.
- The list of ward name spellings came with the data.

## Run it

You need `sqlcmd` and SQL Server 2019 or later, with access to the project folder. The download is about 70 MB.

```powershell
powershell -ExecutionPolicy Bypass -File get-data.ps1
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

It uses `localhost` and your Windows login. For another server, add `-Server <name>` to the second command, but only use one you trust, because the scripts don't check its certificate.

Then open `power-bi/WardFlow.pbip` in Power BI Desktop and refresh. For another server, change the `Server` parameter under Transform data > Edit parameters.

## Data

[synthetic-hospital-data](https://github.com/ThomUK/synthetic-hospital-data) by Tom Smith, MIT licence (see `THIRD_PARTY_NOTICES.txt`).
