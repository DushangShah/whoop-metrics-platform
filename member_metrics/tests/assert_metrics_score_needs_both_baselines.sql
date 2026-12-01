-- A readiness score may only exist when resting heart rate and sleep are present for the day
-- and both baselines have at least 7 observations.
select *
from {{ ref('daily_participant_metrics') }}
where readiness_style_score is not null
  and (rhr_baseline_obs < 7 or sleep_baseline_obs < 7
       or resting_hr_bpm is null or minutes_asleep is null)
