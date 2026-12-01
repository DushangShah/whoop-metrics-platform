-- The metrics table must have exactly one row per row of the daily summary.
select metrics_rows, summary_rows
from (
    select
        (select count(*) from {{ ref('daily_participant_metrics') }}) as metrics_rows,
        (select count(*) from {{ ref('daily_participant_summary') }}) as summary_rows
)
where metrics_rows <> summary_rows
