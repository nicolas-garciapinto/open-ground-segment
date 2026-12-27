-- Silver drops the empty 3-hour intervals, because the day in progress brings its future ones empty.
-- This makes sure that only happens there: every day but the last one has its 8 intervals, once each.
with intervals as (
    select
        cast(interval_start_utc as date)     as day_utc,
        count(*)                             as intervals,
        count(distinct interval_start_utc)   as distinct_intervals
    from {{ ref('geomagnetic_activity') }}
    group by 1
)

select daily.day_utc, intervals.intervals, intervals.distinct_intervals
from {{ ref('space_weather_daily') }} as daily
left join intervals
    on intervals.day_utc = daily.day_utc
where daily.day_utc < (select max(day_utc) from {{ ref('space_weather_daily') }})
  and (coalesce(intervals.intervals, 0) <> 8 or intervals.distinct_intervals <> 8)
