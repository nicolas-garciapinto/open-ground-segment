-- El último juego de elementos de cada satélite: una fila por satélite.
-- Base para todo lo que propague la órbita hacia el presente (posiciones, trazas).
select
    gp_id,
    norad_cat_id,
    epoch_utc,
    created_at_utc,
    mean_motion_rev_day,
    eccentricity,
    inclination_deg,
    raan_deg,
    arg_of_perigee_deg,
    mean_anomaly_deg,
    bstar,
    mean_motion_dot,
    mean_motion_ddot,
    element_set_no,
    rev_at_epoch,
    semi_major_axis_km,
    mean_altitude_km,
    period_min,
    apoapsis_alt_km,
    periapsis_alt_km
from {{ ref('orbital_elements_latest') }}
qualify row_number() over (partition by norad_cat_id order by epoch_utc desc) = 1
