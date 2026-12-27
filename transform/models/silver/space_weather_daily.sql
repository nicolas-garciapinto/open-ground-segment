-- Daily space weather entity: one row per UT day.
-- The two drivers of drag: the light of the Sun (F10.7) and storms (Ap).
-- Sunspots stay out: F10.7 already covers the cycle and their licence is more restrictive (CC BY-NC).
select
    day_utc,
    bartels_rotation,
    bartels_day,

    f107_obs_sfu,
    f107_adj_sfu,
    ap_daily,

    definitive_flag >= 1    as is_kp_definitive,
    _ingested_at            as downloaded_at_utc

from {{ ref('stg_gfz__kp_ap_f107') }}
