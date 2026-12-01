{{ config(materialized='table') }}

-- Compares readiness_style_score with each participant's own self-reported readiness on the same calendar date.
-- Only morning reports are used (UTC hours 4 to 12, about 81% of all reports), matched on the UTC date of the report.
-- Participant locations were not checked, so the hour window is a choice. If a day has several reports, the earliest is used.
-- Spearman correlation = Pearson correlation of average ranks, computed within each participant.
-- Participants need at least 20 matched days. The score and its weights are placeholders, so this is an exploratory check.

with reports as (

    select
        participant_id,
        to_date(reported_at_utc)    as report_date,
        readiness                   as self_readiness
    from {{ ref('stg_pmdata__wellness') }}
    where readiness is not null
      and hour(reported_at_utc) between 4 and 12
    qualify row_number() over (
        partition by participant_id, to_date(reported_at_utc)
        order by reported_at_utc
    ) = 1

),

matched as (

    select
        m.participant_id,
        m.readiness_style_score,
        m.rhr_vs_baseline_bpm,
        m.sleep_vs_baseline_minutes,
        r.self_readiness
    from {{ ref('daily_participant_metrics') }} m
    join reports r
        on  r.participant_id = m.participant_id
        and r.report_date = m.summary_date
    where m.readiness_style_score is not null

),

ranked as (

    select
        participant_id,
        rank() over (partition by participant_id order by readiness_style_score)
            + (count(*) over (partition by participant_id, readiness_style_score) - 1) / 2.0 as rank_score,
        rank() over (partition by participant_id order by rhr_vs_baseline_bpm)
            + (count(*) over (partition by participant_id, rhr_vs_baseline_bpm) - 1) / 2.0 as rank_rhr_dev,
        rank() over (partition by participant_id order by sleep_vs_baseline_minutes)
            + (count(*) over (partition by participant_id, sleep_vs_baseline_minutes) - 1) / 2.0 as rank_sleep_dev,
        rank() over (partition by participant_id order by self_readiness)
            + (count(*) over (partition by participant_id, self_readiness) - 1) / 2.0 as rank_self
    from matched

)

select
    participant_id,
    count(*)                                  as matched_days,
    round(corr(rank_score, rank_self), 3)     as spearman_score_vs_self,
    round(corr(rank_rhr_dev, rank_self), 3)   as spearman_rhr_dev_vs_self,
    round(corr(rank_sleep_dev, rank_self), 3) as spearman_sleep_dev_vs_self
from ranked
group by participant_id
having count(*) >= 20
