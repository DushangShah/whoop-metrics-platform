-- Each participant has at most one reading per timestamp after repeats are removed.
select participant_id, reading_time_local, count(*) as n
from {{ ref('stg_pmdata__heart_rate') }}
group by participant_id, reading_time_local
having count(*) > 1
