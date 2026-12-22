-- Medidas de la órbita: una fila por satélite y observación (última versión publicada).
-- Solo aritmética sobre juegos consecutivos del mismo satélite: ninguna regla ni etiqueta.
with elements as (
    select * from {{ ref('orbital_elements_latest') }}
),

satellite as (
    select * from {{ ref('satellite_current') }}
),

with_previous as (
    select
        *,
        lag(epoch_utc)          over w as previous_epoch_utc,
        lag(semi_major_axis_km) over w as previous_semi_major_axis_km
    from elements
    window w as (partition by norad_cat_id order by epoch_utc)
),

measured as (
    select
        *,
        (epoch(epoch_utc) - epoch(previous_epoch_utc)) / 3600.0                    as delta_t_hours,
        (semi_major_axis_km - previous_semi_major_axis_km) * 1000                   as delta_a_m,
        sqrt({{ var('mu_km3_s2') }} / semi_major_axis_km) * 1000                    as circular_velocity_m_s
    from with_previous
)

select
    -- identidad
    measured.norad_cat_id,
    satellite.fleet_name,
    satellite.mission,
    measured.gp_id,

    -- tiempo
    measured.epoch_utc,
    measured.created_at_utc,
    measured.publication_lag_hours,
    measured.previous_epoch_utc,
    measured.delta_t_hours,

    -- órbita en esta época
    measured.semi_major_axis_km,
    measured.mean_altitude_km,
    measured.periapsis_alt_km,
    measured.apoapsis_alt_km,
    measured.inclination_deg,
    measured.eccentricity,
    measured.raan_deg,
    measured.period_min,
    measured.bstar,

    -- cambios respecto a la época anterior
    measured.delta_a_m,
    measured.delta_a_m / (measured.delta_t_hours / 24)                              as delta_a_rate_m_per_day,
    measured.circular_velocity_m_s * measured.delta_a_m
        / (2 * measured.semi_major_axis_km * 1000) * 100                            as delta_v_equivalent_cm_s

from measured
inner join satellite
    on satellite.norad_cat_id = measured.norad_cat_id
