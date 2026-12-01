# Wearable Metrics Platform

![checks](https://github.com/DushangShah/whoop-metrics-platform/actions/workflows/checks.yml/badge.svg)

A data engineering project that turns raw smartwatch data from 16 people into tested daily metrics, using Snowflake, dbt and PySpark. It is built on the public PMData dataset.

I built it to practise the parts of data engineering I think matter most: loading messy real data, keeping the raw layer untouched, cleaning it in versioned SQL, and proving with tests that nothing was lost or silently changed.

Built by Dushang Shah (github.com/DushangShah).

## What it does

```
PMData files (CSV and nested JSON)
  -> PySpark flattens the JSON and writes Parquet        spark_jobs/
  -> files are uploaded to a Snowflake internal stage    ingestion/
  -> COPY INTO raw tables (values kept as loaded)        snowflake/
  -> dbt staging models: types, repeats, flags           member_metrics/models/staging/
  -> dbt marts: daily summary and daily metrics          member_metrics/models/marts/
  -> 71 dbt data tests run on every build                member_metrics/tests/
```

A full `dbt build` (9 models and 71 data tests) takes under 20 seconds on an X-Small warehouse.

## The data

PMData (Thambawita et al., "PMData: A Sports Logging Dataset", ACM MMSys 2020), licensed CC BY 4.0 according to the dataset page. It covers 16 participants from 2019-11-01 to 2020-03-31. The raw files are not stored in this repository.

| Source | Rows loaded | Notes |
|---|---|---|
| Heart rate (JSON) | 20,991,392 | Matches the figure reported for the 16-person version. 5,898 exact repeated timestamps are removed in staging, leaving 20,985,494 |
| Sleep logs (nested JSON) | 2,064 | 2,001 unique log IDs. Two record types, stages and classic, are kept in separate columns |
| Sleep score (CSV) | 1,836 | Sleep scores per participant. 1,834 of them match a sleep log by ID |
| Wellness, self-reported (CSV) | 1,747 | Mood, stress, readiness and similar ratings |
| Zone minutes (JSON) | 2,178 | Minutes per heart rate zone per day |
| Resting heart rate (JSON) | 1,803 | Only 14 of 16 participants have this file |

## Design decisions

- **Raw tables keep everything.** Values are stored as loaded, including duplicates and placeholder values. Cleaning happens in dbt staging models, so the original is always there to compare against.
- **Row counts are checked at every step.** Each load was compared with the count in the source files, and dbt tests compare staging tables with the raw tables.
- **Duplicates are removed only after checking they are exact copies.** Repeated heart rate timestamps never differ in bpm or confidence. Repeated sleep logs differ only inside the stage summary (in the pairs I inspected, the 30-day-average field), and a test enforces that every column kept in staging agrees across copies.
- **Placeholder zeros become missing values.** A resting heart rate of 0 never comes with a date, so it is treated as "no reading" and flagged. On the wellness ratings, a zero on a 1 to 5 scale is treated as "not answered". Both are my interpretation of the pattern, not statements from the dataset authors, and both are documented.
- **No joins on time across time zones.** Heart rate and sleep times are local clock readings with no time zone, while the sleep score and wellness times are UTC. Sleep tables are joined on log ID instead.
- **A fixed coverage benchmark was rejected after looking at the data.** A perfect 5-second rhythm would give 17,280 readings a day, but a typical day sits at 50 to 75% of that, so a fixed cut-off would have discarded almost every day.
- **Access.** A dedicated Snowflake service user with key-pair login and a limited role, an X-Small warehouse that suspends after 60 seconds, and a resource monitor as a spending cap. The private key never enters the repository.

## Daily metrics

`daily_participant_summary` has one row per participant per local day (2,288 rows) from heart rate, zone minutes, resting heart rate and sleep. Reconciliation tests check that the totals from each source match its staging table.

`daily_participant_metrics` adds two simplified measures. They are proxies I designed, not WHOOP's or Fitbit's formulas, and the score has had only the exploratory check described under Validation:

- **`load_points`** is weighted zone minutes: 1 x zone 1 + 2 x zone 2 + 3 x zone 3. The weights are my choice and I have not checked what the zones mean.
- **`readiness_style_score`** compares a day's resting heart rate and sleep with the same person's previous 14 days (at least 7 observations needed). 50 means typical for that person. The weights (-4 per bpm of resting heart rate above baseline, +6 per extra hour of sleep above baseline) are placeholders.

Results: 1,725 days have usable load (zone coverage of at least 0.8, an adjustable choice) and 1,432 days from 14 participants have a readiness-style score. The scores run from 5 to 94.4 with a median of 51.1 and none hit the 0 or 100 limits. A median near 50 is expected from the design, because each score is a deviation from the person's own baseline. It says nothing about whether the score is meaningful.

## Validation against self-reported readiness

The wellness data holds each participant's own morning readiness rating, so I compared it with `readiness_style_score` on the same date. This is exploratory: the weights were chosen before looking at this comparison and have not been tuned on it.

Method: morning reports only (UTC hours 4 to 12, about 81% of reports), matched on the report date, one Spearman rank correlation per participant, at least 20 matched days each. Participant locations were not checked, so the hour window is an assumption.

Result for 12 participants and 935 matched days:

| | Median correlation | Participants in the expected direction |
|---|---|---|
| Score vs self-reported readiness | 0.106 | 11 of 12 positive |
| Resting heart rate vs own baseline (higher should mean lower readiness) | -0.115 | 9 of 12 negative |
| Sleep minutes vs own baseline (more should mean higher readiness) | 0.064 | 8 of 12 positive |

Individual score correlations run from -0.054 to 0.47. Only p02 (31 matched days) and p08 (81) clearly exceed what chance alone would produce for their number of days, and that check treats days as independent, which they are not.

What this means: a weak but mostly consistent positive link, carried more by resting heart rate than by sleep duration. It is not strong evidence that the score is useful. Changing the weights now to fit these results would overstate how well the score works, so they were left as they are. p03 and p16 have scores but fewer than 20 matched morning reports, and p12 and p13 have no score.

## Things the tests and checks found

- 5 of 1,747 wellness rows had ratings of zero on a 1 to 5 scale, none above the scale.
- 145 resting heart rate rows are placeholders. 103 of the 107 days with no heart rate readings have one.
- 9 sleep records, all on 2020-03-29, show exactly one extra hour in bed. A likely explanation is a clock change, but participant locations were not checked, so it is not confirmed.
- 2 sleep records have an efficiency of 0 on that same night.
- Participants differ a lot in completeness: main sleeps per participant range from 8 to 150, and p13 has only 81 days in total.

More detail is in `docs/dataset.md`, and `docs/progress-log.md` records the work as it happened.

## Limitations

- Only 16 participants, so nothing here is a general finding. It is a demonstration of method.
- The readiness-style score and load points use placeholder weights. The score's only check is the weak exploratory comparison above, and load points have not been checked against anything. This dataset has no heart rate variability, so the score uses only resting heart rate and sleep.
- Load points are only comparable within one person: median daily load ranges from 17 to 288 across participants, and I have not investigated why.
- Wellness ratings are used only in the validation above, matched by date for morning reports. Participant locations were not checked, so that matching rests on an assumption.
- The meaning of the heart rate `confidence` field, the sleep `infoCode` field and the heart rate zones is not documented in the dataset, so none of them is used for filtering.
- The data volume is small. PySpark is used to flatten nested JSON and is designed to scale, but about 21 million rows could be handled without it.
- GitHub Actions runs a secret scan, a Python syntax check and `dbt parse` on every push. It does not run the dbt tests, because those need a live Snowflake connection, and there is no pipeline schedule.

## Run it yourself

1. Download PMData from `https://datasets.simula.no/pmdata` and unzip it to `~/local-data/pmdata` (the scripts expect this path).
2. Install Python 3.12 and Java 17, then:
   ```
   python3.12 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   ```
3. Create a Snowflake account and a key pair:
   ```
   mkdir -p ~/.snowflake
   openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out ~/.snowflake/rsa_key.p8 -nocrypt
   openssl rsa -in ~/.snowflake/rsa_key.p8 -pubout -out ~/.snowflake/rsa_key.pub
   ```
4. Run `snowflake/00_setup_account.sql` as ACCOUNTADMIN after replacing `REPLACE_WITH_PUBLIC_KEY` with your public key on one line, without the BEGIN and END lines.
5. Set `SNOWFLAKE_ACCOUNT` (for example `orgname-accountname`) and `SNOWFLAKE_PRIVATE_KEY_PATH` in your shell.
6. Upload and process the data:
   ```
   python ingestion/upload_csvs_to_stage.py
   python spark_jobs/zone_minutes.py
   python spark_jobs/resting_heart_rate.py
   python spark_jobs/sleep_logs.py
   python spark_jobs/heart_rate.py
   python ingestion/upload_processed_to_stage.py zone_minutes resting_heart_rate sleep_logs heart_rate
   ```
7. Run `snowflake/02_load_csv_tables.sql` and the files `03` to `06` in a Snowflake worksheet to create and load the raw tables.
8. Build and test:
   ```
   cd member_metrics
   dbt build
   ```

## Repository layout

```
ingestion/       upload scripts (CSV files and Spark output) to the Snowflake stage
spark_jobs/      PySpark jobs that flatten the nested JSON into Parquet
snowflake/       account setup and raw table load scripts
member_metrics/  the dbt project (staging and marts models, tests)
docs/            dataset notes, decisions and a progress log
results/         CSV snapshot of the final tables, so results can be seen without Snowflake
.github/         GitHub Actions checks (no Snowflake account needed)
```
