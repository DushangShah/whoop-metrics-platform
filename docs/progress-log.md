# Progress log

## 2026-11-02
- Downloaded PMData (16 participants, about 3 GB), kept it outside git and iCloud, linked at data/raw/pmdata
- Inspected layouts and formats, wrote docs/dataset.md
- Found quirks: missing zone keys, placeholder zero resting heart rates, mixed time formats, nested sleep JSON
- Learned: join on IDs when time zones are unclear, JSON lists need multiLine in Spark
- Next: load the first files into Snowflake

## 2026-11-03
- Installed Java 17, verified local Spark, pinned pandas below 3 for PySpark
- Created Snowflake file format CSV_FORMAT and internal stage PMDATA_STAGE under the TRANSFORMER role
- Wrote ingestion/upload_csvs_to_stage.py (key-pair login, one stage folder per participant), uploaded 32 CSV files
- Loaded RAW_SLEEP_SCORE (1,836 rows) and RAW_WELLNESS (1,747 rows) with COPY INTO, raw values kept as text, with source file and participant recorded
- Checked: 16 participants in both tables, and row counts match the published dataset description
- Learned: a stage is a loading dock, COPY INTO moves staged files into tables, METADATA$FILENAME records where each row came from, and every new Snowflake SQL file needs USE WAREHOUSE before querying tables

## 2026-11-05
- dbt build found 5 wellness rows with zeros on a 1 to 5 scale (all other tests passed)
- Inspected the rows, decided zeros mean not answered, updated the staging model, added a blank-entry guard test, documented the decision
- Learned: a failing test is information, so look at the rows before changing the test or the data

## 2026-11-06
- Wrote spark_jobs/zone_minutes.py (explicit schema, multiLine, FAILFAST) and flattened zone minutes to Parquet
- Uploaded the Parquet to the stage and loaded RAW_ZONE_MINUTES: 2,178 rows, 16 participants, 0 load errors
- Found my earlier missing-zone-key note was wrong (a truncated preview); corrected the docs
- Learned: never infer a data rule from a truncated preview, and reconcile row counts after each load

## 2026-11-10
- Added dbt source and staging model for zone minutes (real date, unique day key, coverage_share), with unique, not_null, range, add-up and date-window tests
- Learned: median day covers about 95.5% of 1440 minutes and only 1 day is complete, so coverage must travel with any metric built on zone minutes

## 2026-11-14
- Wrote spark_jobs/resting_heart_rate.py, made the upload script take folder names, loaded RAW_RESTING_HEART_RATE (1,803 rows, matched Spark's counts)
- Found 145 placeholder rows: heart rate 0 and a missing date always occur together, no exceptions
- Found p12 and p13 have no resting_heart_rate.json, so only 14 of 16 participants appear (reason not documented)

## 2026-11-14
- Added dbt source and staging model for resting heart rate: placeholder zeros become NULL with an is_placeholder flag, both date fields parsed
- Added range, placeholder-consistency, date-agreement and placeholder-share tests
- Learned: a zero never comes with a date, so the flag is exact. The inner date format (MM/DD/YY) is tested, not assumed

## 2026-11-19
- Inspected the repeated sleep logs and the time-in-bed gaps before modelling. Found the gap is exactly 60 minutes on one date only (2020-03-29) and the efficiency zeros fall on that same night
- Added dbt source, staging model and tests for sleep logs (duplicates collapsed with a test proving the kept columns agree, a test for the clock-change gap, one main sleep per day)
- Learned: let a test check a hypothesis about the data, so a wrong guess fails loudly

## 2026-11-21
- Inspected all 16 heart_rate.json files (21M readings) before writing the job: order, repeats, gaps, confidence, extreme values
- Wrote spark_jobs/heart_rate.py (Parquet first, then checks on the written files) and loaded RAW_HEART_RATE with every reading kept
- Learned: reconcile row counts against a published figure when one exists, and let tests check guesses about the data

## 2026-11-29
- Built daily_participant_summary: one row per participant per local day from heart rate, zone minutes, resting heart rate and sleep (wellness left out until its UTC times are aligned)
- Added reconciliation tests so each source's totals in the summary match its staging table
- Learned: a join can silently drop or duplicate rows, so every join needs a test that totals match

## 2026-11-30
- Moved to a new Snowflake account and rebuilt everything from the repo (setup SQL with the key swapped in by a shell command, re-uploaded files, ran load scripts, rebuilt dbt). All six staging row counts matched the numbers recorded before the move
- Checked the daily summary: totals reconcile (20,985,494 readings, 2,288 unique participant-days), dbt build 67 of 67 passing
- Learned: a fixed benchmark can be wrong for the data (a typical day is 50 to 75% of a perfect 5-second rhythm), so look at the distribution before choosing a cut-off

## 2026-11-30
- Built daily_participant_metrics: weighted zone-minute load and a readiness-style score against each person's own previous 14 days (placeholder weights, not validated, wellness not used)
- Added tests: row count matches the summary, score within 0 to 100, score only with both baselines, baseline window at most 14 days. dbt build: 76 of 76 passing
- Learned: personal baselines fix the original guide's flaw of scoring absolute numbers

## 2026-12-01
- Added readiness_validation_by_participant (within-person Spearman correlation against self-reported morning readiness), with tests. dbt build: 80 of 80 passing
- Result: weak but mostly consistent positive link (median 0.106, 11 of 12 positive). Weights were not retuned on these results
- Updated the README with the validation and corrected its limitations and counts
- Learned: report a weak result as it is, and do not tune a score on the data you test it with
