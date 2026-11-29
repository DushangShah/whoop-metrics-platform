-- Observed bpm runs 30 to 210. The 25 to 230 limits are our choice. Any row returned makes the test fail.
select *
from {{ ref('stg_pmdata__heart_rate') }}
where bpm not between 25 and 230
