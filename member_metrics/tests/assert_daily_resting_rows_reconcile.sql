-- Days with a resting heart rate row in the summary must equal the rows in the resting heart rate staging table.
select summary_days, stg_rows
from (
    select
        (select count_if(resting_hr_is_placeholder is not null) from {{ ref('daily_participant_summary') }}) as summary_days,
        (select count(*) from {{ ref('stg_pmdata__resting_heart_rate') }})                                  as stg_rows
)
where summary_days <> stg_rows
