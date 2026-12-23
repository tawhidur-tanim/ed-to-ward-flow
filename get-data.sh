#!/usr/bin/env bash
# Downloads the synthetic hospital sample (70 MB) and unzips the files used here.
set -euo pipefail
cd "$(dirname "$0")"
commit=10f840dbe7172b781bbf58a99dce34ab8d879d49
mkdir -p data
curl -fL -o data/sample-csv.zip "https://raw.githubusercontent.com/ThomUK/synthetic-hospital-data/$commit/data/v3/sample/sample-csv.zip"
unzip -o data/sample-csv.zip layer1/ed_attendances.csv layer1/pas_adt_events.csv layer1/pas_patients.csv \
    reference/wards.csv derived/ref_ward_names.csv aggregate/midnight_census.csv \
    answers/mess_log.csv answers/truth/stays.csv answers/truth/spells.csv -d data
chmod -R a+rX data
