-- Days with zone minutes in the summary must equal the rows in the zone minutes staging table.
select summary_days, stg_rows
from (
    select
        (select count_if(zone_total_minutes is not null) from {{ ref('daily_participant_summary') }}) as summary_days,
        (select count(*) from {{ ref('stg_pmdata__zone_minutes') }})                                  as stg_rows
)
where summary_days <> stg_rows
