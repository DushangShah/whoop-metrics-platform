-- Observed range: 2019-11-01 00:00:02 to 2020-03-31 23:59:58. The window below adds slack.
select *
from {{ ref('stg_pmdata__heart_rate') }}
where reading_time_local not between '2019-10-31' and '2020-04-02'
