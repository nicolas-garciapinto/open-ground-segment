-- Space weather, one row per UTC day. The Bartels rotation is an attribute of the day: see dim_date.
select
    day_utc,
    f107_obs_sfu,
    f107_adj_sfu,
    ap_daily,
    is_kp_definitive,
    downloaded_at_utc
from {{ ref('space_weather_daily') }}
