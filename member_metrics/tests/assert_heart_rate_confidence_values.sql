-- confidence takes the values 0 to 3 in the data. Anything else is new and needs a look.
select *
from {{ ref('stg_pmdata__heart_rate') }}
where confidence not in (0, 1, 2, 3)
