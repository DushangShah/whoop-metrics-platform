-- Limits are our choice. Any row returned makes the test fail.
select *
from {{ ref('daily_participant_summary') }}
where hr_readings < 0
   or (hr_avg_bpm is not null and hr_avg_bpm not between 30 and 210)
   or (zone_total_minutes is not null and zone_total_minutes > 1440)
   or summary_date not between '2019-10-31' and '2020-04-02'
