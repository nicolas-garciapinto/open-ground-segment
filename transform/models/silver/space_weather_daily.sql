-- Entidad clima espacial diario: una fila por día UT.
-- Los dos motores del rozamiento: la luz del Sol (F10.7) y las tormentas (Ap).
-- Las manchas solares no pasan: F10.7 ya cubre el ciclo y su licencia es más restrictiva (CC BY-NC).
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
