-- Reconciliation: distinct (participant, time) pairs in the raw table must equal the rows in staging,
-- so removing repeats removed nothing else.
select raw_pairs, stg_rows
from (
    select
        (select count(*) from (
            select distinct participant_id, reading_time_raw
            from {{ source('raw', 'raw_heart_rate') }}
        )) as raw_pairs,
        (select count(*) from {{ ref('stg_pmdata__heart_rate') }}) as stg_rows
)
where raw_pairs <> stg_rows
