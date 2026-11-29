{{ config(materialized='table') }}

-- One row per participant per reading time. About 21 million rows, so this is a table, not a view.
-- Repeated timestamps are exact copies (checked in Spark: never different in bpm or confidence),
-- so select distinct is safe. A test enforces one row per participant and time.
-- reading_time_local is a local clock reading with no time zone. Do not join it to UTC timestamps.
-- is_bpm_over_200 flags readings above 200 bpm. They are kept, not removed.
-- confidence (0 to 3) is kept as is. Its meaning is not documented, so nothing filters on it.

with source as (

    select participant_id, reading_time_raw, bpm, confidence
    from {{ source('raw', 'raw_heart_rate') }}

),

deduped as (

    select distinct participant_id, reading_time_raw, bpm, confidence
    from source

)

select
    participant_id,
    try_to_timestamp_ntz(reading_time_raw, 'YYYY-MM-DD HH24:MI:SS') as reading_time_local,
    bpm,
    confidence,
    (bpm > 200) as is_bpm_over_200
from deduped
