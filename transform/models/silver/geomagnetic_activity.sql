-- Geomagnetic activity entity: one row per 3-hour interval, the grain of Kp and ap.
-- A storm lasts hours: the daily value dilutes it, the interval places it against the epoch of each element set.
with daily as (
    select * from {{ ref('stg_gfz__kp_ap_f107') }}
),

slots as (
    select
        daily.day_utc,
        slot,                                                                   -- 0 = 00–03 UT … 7 = 21–24 UT
        [{% for i in range(1, 9) %}kp_{{ i }}{{ ", " if not loop.last }}{% endfor %}][slot + 1] as kp,
        [{% for i in range(1, 9) %}ap_{{ i }}{{ ", " if not loop.last }}{% endfor %}][slot + 1] as ap,
        daily.definitive_flag >= 1                                              as is_kp_definitive
    from daily
    cross join range(8) as slots(slot)
)

select
    cast(day_utc as timestamp) + to_hours(3 * slot)         as interval_start_utc,
    cast(day_utc as timestamp) + to_hours(3 * (slot + 1))   as interval_end_utc,
    kp,
    ap,
    is_kp_definitive

from slots
-- The day in progress brings its future intervals empty: they are not gaps, they have not happened yet.
where kp is not null or ap is not null
