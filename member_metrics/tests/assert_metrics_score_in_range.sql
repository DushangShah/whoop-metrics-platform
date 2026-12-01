-- The score is clamped to 0 to 100. Load points cannot be negative.
select *
from {{ ref('daily_participant_metrics') }}
where (readiness_style_score is not null and readiness_style_score not between 0 and 100)
   or (load_points is not null and load_points < 0)
