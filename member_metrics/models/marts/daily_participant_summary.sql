{{ config(materialized='table') }}

-- One row per participant per local calendar day, from every staging model except wellness
-- (wellness is UTC and the rest are local clock times with no zone, so it is left out until checked).
-- Sleep is placed on the wake-up date (sleep_date). Naps are summarized separately from main sleep.
-- hr_coverage_vs_5s = readings / 17280. It can exceed 1 because some readings are 1 to 4 seconds apart.
-- Nothing is filtered or capped. Days with no heart rate show 0 readings and an empty average.

with hr_days as (

    select
        participant_id,
        to_date(reading_time_local)      as summary_date,
        count(*)                         as hr_readings,
        round(avg(bpm), 1)               as hr_avg_bpm,
        min(bpm)                         as hr_min_bpm,
        max(bpm)                         as hr_max_bpm,
        count_if(is_bpm_over_200)        as hr_readings_over_200
    from {{ ref('stg_pmdata__heart_rate') }}
    group by 1, 2

),

zone as (

    select
        participant_id,
        zone_date                        as summary_date,
        minutes_below_zone_1,
        minutes_zone_1,
        minutes_zone_2,
        minutes_zone_3,
        total_minutes                    as zone_total_minutes,
        coverage_share                   as zone_coverage_share
    from {{ ref('stg_pmdata__zone_minutes') }}

),

resting as (

    select
        participant_id,
        reading_date                     as summary_date,
        resting_hr_bpm,
        is_placeholder                   as resting_hr_is_placeholder
    from {{ ref('stg_pmdata__resting_heart_rate') }}

),

main_sleep as (

    select
        participant_id,
        sleep_date                       as summary_date,
        sleep_type,
        time_in_bed_minutes,
        minutes_asleep,
        minutes_awake,
        minutes_to_fall_asleep,
        efficiency_pct,
        deep_minutes,
        light_minutes,
        rem_minutes,
        wake_minutes
    from {{ ref('stg_pmdata__sleep_logs') }}
    where is_main_sleep

),

naps as (

    select
        participant_id,
        sleep_date                       as summary_date,
        count(*)                         as nap_count,
        sum(minutes_asleep)              as nap_minutes_asleep
    from {{ ref('stg_pmdata__sleep_logs') }}
    where not is_main_sleep
    group by 1, 2

),

spine as (

    select participant_id, summary_date from hr_days
    union
    select participant_id, summary_date from zone
    union
    select participant_id, summary_date from resting
    union
    select participant_id, summary_date from main_sleep
    union
    select participant_id, summary_date from naps

)

select
    s.participant_id || '|' || to_char(s.summary_date, 'YYYY-MM-DD')   as participant_day_key,
    s.participant_id,
    s.summary_date,
    coalesce(h.hr_readings, 0)                                         as hr_readings,
    round(coalesce(h.hr_readings, 0) / 17280, 4)                       as hr_coverage_vs_5s,
    h.hr_avg_bpm,
    h.hr_min_bpm,
    h.hr_max_bpm,
    coalesce(h.hr_readings_over_200, 0)                                as hr_readings_over_200,
    z.minutes_below_zone_1,
    z.minutes_zone_1,
    z.minutes_zone_2,
    z.minutes_zone_3,
    z.zone_total_minutes,
    z.zone_coverage_share,
    r.resting_hr_bpm,
    r.resting_hr_is_placeholder,
    m.sleep_type,
    m.time_in_bed_minutes,
    m.minutes_asleep,
    m.minutes_awake,
    m.minutes_to_fall_asleep,
    m.efficiency_pct,
    m.deep_minutes,
    m.light_minutes,
    m.rem_minutes,
    m.wake_minutes,
    coalesce(n.nap_count, 0)                                           as nap_count,
    n.nap_minutes_asleep
from spine s
left join hr_days    h on h.participant_id = s.participant_id and h.summary_date = s.summary_date
left join zone       z on z.participant_id = s.participant_id and z.summary_date = s.summary_date
left join resting    r on r.participant_id = s.participant_id and r.summary_date = s.summary_date
left join main_sleep m on m.participant_id = s.participant_id and m.summary_date = s.summary_date
left join naps       n on n.participant_id = s.participant_id and n.summary_date = s.summary_date
