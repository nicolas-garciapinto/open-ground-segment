-- Geomagnetic activity, one row per 3-hour UT interval.
-- An orbit observation joins its interval by rounding epoch_utc down to 3 hours.
select
    cast(interval_start_utc as date) as day_utc,
    interval_start_utc,
    interval_end_utc,
    kp,
    ap,
    is_kp_definitive
from {{ ref('geomagnetic_activity') }}
