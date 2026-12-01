-- Correlations must lie between -1 and 1, and every row must have at least 20 matched days.
select *
from {{ ref('readiness_validation_by_participant') }}
where matched_days < 20
   or abs(spearman_score_vs_self) > 1
   or abs(spearman_rhr_dev_vs_self) > 1
   or abs(spearman_sleep_dev_vs_self) > 1
