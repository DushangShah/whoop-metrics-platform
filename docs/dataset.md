# PMData dataset notes

Source: https://datasets.simula.no/pmdata (checked 2026-11-02)
Citation: Thambawita et al., "PMData: A Sports Logging Dataset", ACM MMSys 2020, DOI 10.1145/3339825.3394926
License: CC BY 4.0 per the source page, so credit the authors when reusing. A third-party mirror lists a non-commercial variant, so recheck before any commercial use.
Raw files are NOT stored in this repo. They live outside git and are linked at data/raw/pmdata.

## What was downloaded
- 16 participant folders (p01 to p16) plus participant-overview.xlsx at the top level
- About 3.0 GB after unzip. For one participant, heart_rate.json is about 79 MB, while most other files are under 15 MB.

## Layout per participant
- fitbit/: one file per metric. heart_rate.json, resting_heart_rate.json, time_in_heart_rate_zones.json, sleep.json, sleep_score.csv, steps.json, calories.json, distance.json, exercise.json, and daily minutes files (sedentary, lightly, moderately, very active)
- pmsys/: wellness.csv, srpe.csv, injury.csv (self-reported)
- googledocs/: reporting.csv (self-reported meals, weight, drinks)

## Observed formats and quirks
- heart_rate.json: one JSON list. Each item has dateTime (no time zone shown) and value with bpm and confidence. Roughly every 5 seconds, with gaps. Meaning of confidence still to verify.
- time_in_heart_rate_zones.json: one item per day, minutes per zone (IN_DEFAULT_ZONE_1 to 3, BELOW_DEFAULT_ZONE_1). Daily totals are near but usually below 1440 (distribution checked 2026-11-06). The first day can be partial.
- resting_heart_rate.json: some days hold placeholder rows with value 0.0 and a null date. Treat as missing.
- sleep.json: nested JSON. startTime uses a space format, endTime uses ISO with T and .000. duration is in milliseconds. Stage counts and minutes sit under levels.summary. dateOfSleep is the wake-up date.
- sleep_score.csv: timestamp ends in Z (UTC). Has sleep_log_entry_id, which looks like sleep.json logId (to verify before joining).
- wellness.csv: effective_time_frame in UTC. Ratings 1 to 5, readiness 0 to 10, soreness_area is a list stored as text.

## Plan for the pipeline
- Spark reads JSON lists with the multiLine option, flattens, writes Parquet.
- Join sleep tables on the log id, not on time.
- Do not join heart rate to UTC tables by time until time zones are checked.
- Small sample (16 people), so results illustrate the method, not general findings.

## Decisions made from data checks
- 2026-11-05: 5 of 1,747 wellness rows (0.3%) failed the rating range test. All were zeros on a 1 to 5 scale, none above the scale.
  Three rows had one zero rating. Two rows (both p05) were entirely zeros.
  Decision: treat a zero on a 1 to 5 rating as "not answered" (NULL). Flag all-zero entries as is_blank_entry and also NULL readiness and sleep duration.
  This is our interpretation of the pattern, not a statement from the dataset authors.
  Guard: a test fails if blank entries exceed 1% of rows.

## Corrections
- 2026-11-06: An earlier note said a zone key can be missing on some days. That came from a truncated file preview. After loading all 2,178 daily rows from 16 participants (2019-11-01 to 2020-03-31), no row has a missing zone key. The Spark job still records any_zone_missing as a guard.

## Resting heart rate coverage
- 2026-11-14: Only 14 of 16 participants have a resting_heart_rate.json file. p12 and p13 have no such file in their fitbit folder (confirmed by listing the folders). The reason is not documented in the dataset page.
- 145 of 1,803 rows are placeholders: heart rate 0 with a missing date. These two always occur together, with no exceptions.
- File sizes differ a lot between participants (p04 is about 4 KB, most are 17 to 19 KB), so days per participant will vary.
- 2026-11-14: p12 also has no lightly_active_minutes.json (the other participant folders checked so far have one). Not used yet.

## Sleep log follow-up (checked 2026-11-19)
- Repeated logIds: in the 5 pairs inspected, the visible deep-stage count and minutes were identical and only thirtyDayAvgMinutes differed (one copy 0.0, the other a real-looking value). Agreement of all kept columns across all 61 differing pairs is enforced by a dbt test.
- Time in bed minus (minutes asleep + minutes awake): stages records have a gap of 0 for 1,902 records and a gap of exactly 60 for 9 records, all on dateOfSleep 2020-03-29. Classic records have a gap of 0 for 131 of 153, other gaps for the rest (not yet examined).
- 2020-03-29 is a date on which, as far as we know, European clocks moved forward. If times are local clock readings, a night spanning the change would show one extra hour in bed. Participant locations were not checked, so this is a likely explanation, not a confirmed one. A dbt test fails if the gap appears on any other date.
- efficiency = 0 occurs on 2 stages records (p08 and p14, both on 2020-03-29 and both with a 60-minute gap). The raw value is kept. efficiency_pct is NULL where the raw value is 0. This is our interpretation: for example p08 was asleep 510 of 637 minutes in bed.
- The staging model drops the 30-day-average columns and the summary text and keeps one copy per participant and logId.

## Heart rate findings (checked 2026-11-21 by reading all 16 heart_rate.json files)
- 20,991,392 readings in total. This matches the 20,991,392 heart rate measurements reported for the 16-person version in the paper "Monitoring and Improving Personalized Sleep Quality from Long-Term Lifelogs" (arXiv 2211.12778).
- Every record has dateTime ("YYYY-MM-DD HH:MM:SS", no time zone) and value with bpm (whole number) and confidence. All files read without errors.
- bpm runs from 30 to 210 with a median of 68. No zeros, nothing below 30. 165 readings are above 200 (not removed, to be flagged).
- Readings are in time order within every file. 5,898 repeated timestamps occur, all with the same bpm.
- Gaps between consecutive readings: 54.9% exactly 5 s, 38.6% 6 to 15 s, 6.2% 1 to 4 s, 0.03% same second, 0.2% longer than a minute. The longest gap is 707 hours (about 29.5 days) for p13, after 2020-02-19 23:17:01.
- Readings per participant range from 634,746 (p13) to 1,613,326 (p08). A perfect 5-second rhythm over the 152 study days would give about 2.6 million, so the fullest participant has about 61% and the thinnest about 24%.
- confidence takes the values 0 to 3 (1.2%, 27.7%, 39.5% and 31.6% of readings). Mean bpm by level: 84.6, 83.4, 76.2, 59.7. The meaning of the levels is not documented, so it is kept and not used to filter.
- Timestamp range: 2019-11-01 00:00:02 to 2020-03-31 23:59:58.
- 2026-11-21 (Spark check on the written Parquet): the 5,898 repeated (participant, time) pairs are exact copies. They never differ in bpm or in confidence. 10 readings are exactly 30 bpm, the minimum.

## Daily summary findings (checked 2026-11-30 on daily_participant_summary)
- 2,288 participant-days for 16 participants, 2019-11-01 to 2020-04-01 (the last day is a sleep date: sleep sits on the wake-up date).
- Heart rate coverage (readings divided by 17,280, one reading every 5 seconds): none 107 days, under 0.25 96, 0.25 to 0.5 384, 0.5 to 0.75 1,647, 0.75 to 1 48, at or above 1 6. A typical day is at 50 to 75% of a perfect 5-second rhythm, so a fixed cut-off on this measure is not used.
- 107 days have no heart rate: 104 of them have a resting heart rate row, 2 have zone minutes, 3 have a main sleep. 5 days have heart rate but no zone minutes. 303 days have heart rate but no main sleep.
- Main sleeps per participant range from 8 (p12) to 150 (p01 and p06). p12 and p13 have no resting heart rate file. p13 has only 81 participant-days.
- Median daily heart rate coverage by participant ranges from 0.34 (p12) to 0.68 (p08).
- 2026-11-30: Of the 107 participant-days with no heart rate readings, 103 have a resting heart rate row that is a placeholder (0.0), 1 has a real resting heart rate value and 3 have no resting heart rate row. Of the 145 placeholder resting heart rate rows in total, 42 fall on days that do have heart rate readings, so a placeholder does not always mean nothing was recorded. The cause of the empty days is not documented.

## Daily metrics findings (checked 2026-11-30 on daily_participant_metrics)
- 2,288 participant-days. 1,725 have usable load (zone coverage at least 0.8, an adjustable choice) and 1,432 have a readiness-style score, from 14 participants. p12 and p13 have none because they have no resting heart rate file.
- readiness_style_score runs from 5 to 94.4 with a median of 51.1 and no values at the 0 or 100 limits. A median near 50 follows from the design (each score is a deviation from the person's own baseline). The weights are placeholders and the score is not validated.
- Median daily load_points per participant ranges from 17 (p16) to 288 (p10). Load is only comparable within one person. The cause of the spread is not investigated.

## Readiness validation findings (checked 2026-12-01)
- Wellness reports (1,747) cluster in the morning: 80.4% fall in UTC hours 05 to 12, 28.4% in hour 08, and 3.8% in hours 21 to 03. Participant locations were not checked.
- Using morning reports only (UTC hours 4 to 12), matched by date, 12 participants have at least 20 matched days (935 days in total). The Spearman correlation between readiness_style_score and self-reported readiness has a median of 0.106, positive for 11 of 12 participants, with values from -0.054 to 0.47. Only p02 and p08 exceed what chance alone would produce for their number of days.
- Resting heart rate versus baseline has a median correlation of -0.115 (negative for 9 of 12, the expected direction). Sleep minutes versus baseline has a median of 0.064 (positive for 8 of 12).
- p03 and p16 have readiness scores but fewer than 20 matched morning reports. The cause was not investigated.
- The score weights were not changed after seeing these results.
