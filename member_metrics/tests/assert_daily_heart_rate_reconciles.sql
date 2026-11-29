-- Total readings in the daily summary must equal the rows in the heart rate staging table.
select hr_sum, stg_rows
from (
    select
        (select sum(hr_readings) from {{ ref('daily_participant_summary') }}) as hr_sum,
        (select count(*) from {{ ref('stg_pmdata__heart_rate') }})            as stg_rows
)
where hr_sum <> stg_rows
