# Results snapshot (2026-12-01)

CSV exports of three tables from this project, saved so the results can be seen without a Snowflake account.

- daily_participant_summary.csv: one row per participant per day (2,288 rows)
- daily_participant_metrics.csv: load points and the readiness-style score (2,288 rows). The score weights are placeholders and the score is only lightly checked, see the main README
- readiness_validation_by_participant.csv: within-person rank correlation between the score and self-reported readiness (12 participants)

Source data: PMData (Thambawita et al., "PMData: A Sports Logging Dataset", ACM MMSys 2020), CC BY 4.0 according to the dataset page. These files are aggregated and derived by me from that data. The raw data is not included.
