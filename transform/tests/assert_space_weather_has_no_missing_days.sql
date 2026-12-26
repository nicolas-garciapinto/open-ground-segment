-- Un día por fecha, sin saltos: devuelve los huecos del calendario.
-- La ingesta ya lo valida; esto lo vigila de forma permanente desde dbt.
with bounds as (
    select min(day_utc) as first_day, max(day_utc) as last_day
    from {{ ref('space_weather_daily') }}
),

calendar as (
    select cast(d as date) as day_utc
    from bounds, range(first_day, last_day + 1, interval 1 day) as t(d)
)

select calendar.day_utc
from calendar
left join {{ ref('space_weather_daily') }} as sw using (day_utc)
where sw.day_utc is null
