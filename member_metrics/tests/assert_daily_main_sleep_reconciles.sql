-- Days with a main sleep in the summary must equal the main sleeps in the sleep staging table.
select summary_days, stg_rows
from (
    select
        (select count_if(time_in_bed_minutes is not null) from {{ ref('daily_participant_summary') }}) as summary_days,
        (select count_if(is_main_sleep) from {{ ref('stg_pmdata__sleep_logs') }})                       as stg_rows
)
where summary_days <> stg_rows
