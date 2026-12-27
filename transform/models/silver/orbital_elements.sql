-- One row per publication of an orbital element set (every version).
-- Grouping republications and numbering versions stays in silver: it answers "is this the same observation?",
-- which is the identity of the entity, not a use case.
with elements as (
    select
        *,
        -- semieje desde la medida primaria (movimiento medio, 8 decimales); el publicado viene redondeado al metro
        pow(
            {{ var('mu_km3_s2') }} / pow(mean_motion_rev_day * 2 * pi() / 86400, 2),
            1.0 / 3
        ) as semi_major_axis_km
    from {{ ref('stg_spacetrack__gp_history') }}
),

-- Space-Track republica a veces la misma observación con una época que baila unos milisegundos
-- (visto en los datos: hasta 0,2 s, con elementos casi idénticos). Agrupamos las épocas que están
-- a menos de epoch_merge_tolerance_s de la anterior: cada grupo es UNA observación con varias versiones.
flagged as (
    select
        *,
        case
            when epoch(epoch_utc) - epoch(lag(epoch_utc) over w) <= {{ var('epoch_merge_tolerance_s') }} then 0
            else 1
        end as starts_new_observation
    from elements
    window w as (partition by norad_cat_id order by epoch_utc, published_at_utc)
),

observations as (
    select
        *,
        sum(starts_new_observation) over (
            partition by norad_cat_id order by epoch_utc, published_at_utc
            rows between unbounded preceding and current row
        ) as observation_seq
    from flagged
),

versioned as (
    select
        *,
        min(epoch_utc) over (partition by norad_cat_id, observation_seq) as observation_epoch_utc
    from observations
)

select
    gp_id,
    norad_cat_id,

    -- bitemporal
    epoch_utc,
    observation_epoch_utc,
    published_at_utc,
    (epoch(published_at_utc) - epoch(epoch_utc)) / 3600.0                       as publication_lag_hours,
    -- Anomalía: publicado ANTES de su época. No puede ser una observación del pasado.
    -- Visto solo en Landsat 8 (2013, 2016-2017); ¿órbitas predichas? Se conserva y se marca; gold no lo usa.
    published_at_utc < epoch_utc                                                as is_published_before_epoch,

    -- versiones de una misma observación (correcciones y republicaciones)
    row_number() over (
        partition by norad_cat_id, observation_epoch_utc order by published_at_utc, gp_id
    )                                                                           as version_number,
    row_number() over (
        partition by norad_cat_id, observation_epoch_utc order by published_at_utc desc, gp_id desc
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
    semi_major_axis_km * (1 - eccentricity) - {{ var('earth_radius_km') }}      as perigee_altitude_km,
    semi_major_axis_km * (1 + eccentricity) - {{ var('earth_radius_km') }}      as apogee_altitude_km,
    1440 / mean_motion_rev_day                                                  as period_min,
    semi_major_axis_published_km,

    -- contexto de esa publicación (aquí se conserva que 100690 se llamó FLEX)
    object_name                                                                 as object_name_at_publication

from versioned
