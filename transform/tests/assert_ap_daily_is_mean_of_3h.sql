-- Contract of the source: Ap is the mean of the eight ap values of the day, rounded.
-- Tolerance: 0.5, what rounding removes. If it fails, GFZ has changed the definition or we read shifted columns.
with daily as (
    select
        day_utc,
        ap_daily,
        (ap_1 + ap_2 + ap_3 + ap_4 + ap_5 + ap_6 + ap_7 + ap_8) / 8.0 as ap_mean
    from {{ ref('stg_gfz__kp_ap_f107') }}
)

select *
from daily
where ap_mean is not null          -- only complete days
  and ap_daily is not null
  and abs(ap_daily - ap_mean) > 0.5
