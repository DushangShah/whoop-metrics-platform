{{ config(materialized='table') }}

-- Simplified daily measures on top of daily_participant_summary. These are proxies, not WHOOP's formulas.
-- load_points = 1 x zone 1 + 2 x zone 2 + 3 x zone 3 minutes. The weights are our choice. Zone meanings are not checked.
-- Baselines: each participant's own average over the previous 14 days (today excluded), needing at least 7 observations.
-- readiness_style_score: 50 means typical for this person. -4 per bpm of resting heart rate above baseline,
-- +0.1 per minute of sleep above baseline, clamped to 0 to 100. The weights are placeholders and are NOT validated.
-- Wellness is not used (UTC times, not yet aligned with local dates).

{% set min_zone_coverage = var('min_zone_coverage', 0.8) %}
{% set min_baseline_obs = 7 %}

with base as (

    select
        *,
        (1 * minutes_zone_1 + 2 * minutes_zone_2 + 3 * minutes_zone_3) as load_points
    from {{ ref('daily_participant_summary') }}

),

baseline as (

    select
        a.participant_day_key,
        count(b.resting_hr_bpm)             as rhr_baseline_obs,
        round(avg(b.resting_hr_bpm), 2)     as rhr_baseline_avg,
        count(b.minutes_asleep)             as sleep_baseline_obs,
        round(avg(b.minutes_asleep), 2)     as sleep_baseline_avg
    from base a
    left join base b
        on  b.participant_id = a.participant_id
        and b.summary_date between dateadd(day, -14, a.summary_date) and dateadd(day, -1, a.summary_date)
    group by a.participant_day_key

),

joined as (

    select
        b.participant_day_key,
        b.participant_id,
        b.summary_date,
        b.load_points,
        b.zone_coverage_share,
        coalesce(b.zone_coverage_share >= {{ min_zone_coverage }}, false) as is_load_day_usable,
        b.resting_hr_bpm,
        bl.rhr_baseline_avg,
        bl.rhr_baseline_obs,
        case when bl.rhr_baseline_obs >= {{ min_baseline_obs }} and b.resting_hr_bpm is not null
             then round(b.resting_hr_bpm - bl.rhr_baseline_avg, 2) end as rhr_vs_baseline_bpm,
        b.minutes_asleep,
        bl.sleep_baseline_avg,
        bl.sleep_baseline_obs,
        case when bl.sleep_baseline_obs >= {{ min_baseline_obs }} and b.minutes_asleep is not null
             then round(b.minutes_asleep - bl.sleep_baseline_avg, 2) end as sleep_vs_baseline_minutes
    from base b
    join baseline bl on bl.participant_day_key = b.participant_day_key

),

scored as (

    select
        *,
        case when rhr_vs_baseline_bpm is not null and sleep_vs_baseline_minutes is not null
             then least(100, greatest(0, round(50 - 4 * rhr_vs_baseline_bpm + 0.1 * sleep_vs_baseline_minutes, 1)))
        end as readiness_style_score
    from joined

)

select
    *,
    (readiness_style_score is not null) as is_readiness_day_usable
from scored
