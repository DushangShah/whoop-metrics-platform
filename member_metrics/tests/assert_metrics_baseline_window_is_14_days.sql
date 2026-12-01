-- A baseline looks at the previous 14 days only, so it can never have more than 14 observations.
select *
from {{ ref('daily_participant_metrics') }}
where rhr_baseline_obs > 14 or sleep_baseline_obs > 14
