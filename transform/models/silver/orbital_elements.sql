-- Una fila por publicación de un juego de elementos orbitales (todas las versiones).
with elements as (
    select * from {{ ref('stg_spacetrack__gp_history') }}
)

select
    gp_id,
    norad_cat_id,

    -- bitemporal
    epoch_utc,
    created_at_utc,
    date_diff('second', epoch_utc, created_at_utc) / 3600.0                     as publication_lag_hours,

    -- versiones: una misma época puede publicarse varias veces (correcciones)
    row_number() over (
        partition by norad_cat_id, epoch_utc order by created_at_utc, gp_id
    )                                                                           as version_number,
    row_number() over (
        partition by norad_cat_id, epoch_utc order by created_at_utc desc, gp_id desc
    ) = 1                                                                       as is_latest_version,

    -- elementos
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

    -- derivados físicos
    semi_major_axis_km,
    semi_major_axis_km - {{ var('earth_radius_km') }}                           as mean_altitude_km,
    period_min,
    apoapsis_alt_km,
    periapsis_alt_km,

    -- contexto de esa publicación (aquí se conserva que 100690 se llamó FLEX)
    object_name                                                                 as object_name_at_publication

from elements
