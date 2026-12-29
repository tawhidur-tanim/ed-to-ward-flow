# Notes

## The rules

- **Ward stays:** cancelled messages are dropped and merged patient records are joined. A move is ignored if another follows within five minutes.
- **Matching:** it takes the ward visit that started closest to the decision to admit, from an hour before to 48 hours after.
- **Monthly A&E figures:** a practice version of what hospitals send to NHS England. A month is blocked if it fails its checks.

Columns and measures are in the [data dictionary](data-dictionary.md).

## How accurate it is

These counts cover both A&E departments.

- 98.4% of the true ward stays are found.
- 614 other departures are wrongly recorded just inside four hours. Ward records can't fix those, so the true four-hour figure at the major A&E is below 60.0%.
- 140 admitted patients weren't matched and keep their recorded time. At the major A&E, the true number of 12-hour waits is 857, not 829.

## Another server

Add `-Server <name>` to `run-all.ps1`, and change it in Power BI under Transform data > Edit parameters. The certificate isn't checked, so only use a server you trust.
