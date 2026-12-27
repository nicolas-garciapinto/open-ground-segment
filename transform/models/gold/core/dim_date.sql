-- One row per UTC day, from the start of the space weather series (1932) to the end of the current year.
{{ config(materialized='table') }}

with days as (
    select cast(day as date) as day_utc
    from generate_series(
        timestamp '1932-01-01',
        timestamp '{{ run_started_at.strftime("%Y") }}-12-31',
        interval 1 day
    ) as calendar(day)
)

select
    day_utc,
    year(day_utc)                                               as year,
    month(day_utc)                                              as month,
    dayofyear(day_utc)                                          as day_of_year,

    -- fixed equinox dates (20 March, 22 September), at most a day away from the real ones.
    -- The one closest to a day in January is that of the previous September.
    least(
        abs(day_utc - make_date(year(day_utc), 3, 20)),
        abs(day_utc - make_date(year(day_utc), 9, 22)),
        abs(day_utc - make_date(year(day_utc) - 1, 9, 22)),
        abs(day_utc - make_date(year(day_utc) + 1, 3, 20))
    )                                                           as days_from_equinox,

    -- 27-day periods counted from 8 February 1832, both numbers starting at 1
    (day_utc - date '1832-02-08') // 27 + 1                     as bartels_rotation,
    (day_utc - date '1832-02-08') % 27 + 1                      as bartels_day
from days
