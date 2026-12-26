-- La mejor estimación disponible hoy de cada observación: la última versión publicada.
-- Una fila por satélite y observación (épocas republicadas con milisegundos de diferencia cuentan como una). Para reproducir lo que se sabía en un momento pasado, usar silver.orbital_elements.
select
    gp_id,
    norad_cat_id,
    epoch_utc,
    observation_epoch_utc,
    created_at_utc,
    publication_lag_hours,
    version_number,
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
    periapsis_alt_km,
    object_name_at_publication
from {{ ref('orbital_elements') }}
where is_latest_version
 and not is_published_before_epoch
