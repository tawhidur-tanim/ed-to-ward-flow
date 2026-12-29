# From A&E to the ward

A&E records sometimes say a patient has left when they are still waiting for a bed. This finds when they really reached the ward and works out the waiting times again.

SQL Server and Power BI. The hospital data is synthetic.

![Power BI page comparing recorded and corrected A&E waits](docs/power-bi.jpg)

## What changed

| Major A&E, three years | As recorded | Corrected |
|---|---|---|
| Left within four hours | 68.3% | 60.0% |
| Over 12 hours after the decision to admit | 334 | 829 |

The data comes with the true answers, which only the tests use. Across both A&E departments, 4,180 of the 4,414 wrong departure times are fixed to within a minute. The [notes](docs/notes.md) say what it misses.

## How it works

```mermaid
flowchart LR
    msg[139,000 ward messages] --> stays[Ward stays]
    ed[A&E records] --> match[Match each admission<br>to a ward visit]
    stays --> match
    match --> later[Use the ward time<br>if it is later]
    later --> bi[Power BI]
    later --> month[Monthly A&E figures]
```

## Run it

You need `sqlcmd` and SQL Server 2019 or later, able to read the project folder. The download is about 70 MB.

```powershell
powershell -ExecutionPolicy Bypass -File get-data.ps1
powershell -ExecutionPolicy Bypass -File run-all.ps1
```

This rebuilds the tables in a database called `WardFlow` on `localhost`, using your Windows login. Then open `power-bi/WardFlow.pbip` and refresh.

## Data

[synthetic-hospital-data](https://github.com/ThomUK/synthetic-hospital-data) by Tom Smith, MIT licence (see [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt)).
