-- Fails if more than 0.1% of readings are above 200 bpm. About 0.0008% today. The 0.1% limit is our choice.
select share_over_200
from (
    select count_if(is_bpm_over_200) / count(*) as share_over_200
    from {{ ref('stg_pmdata__heart_rate') }}
)
where share_over_200 > 0.001
