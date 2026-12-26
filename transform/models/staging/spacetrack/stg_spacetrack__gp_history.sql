-- Staging: una fila por fila de bronce. Solo tipos y nombres; ninguna lógica.
with source as (
    select * from {{ source('spacetrack', 'gp_history') }}
)

select
    -- claves
    cast(GP_ID as bigint)               as gp_id,
    cast(NORAD_CAT_ID as integer)       as norad_cat_id,

    -- tiempo: válido (época) y de registro (publicación). Ambos en UTC.
    cast(EPOCH as timestamp)            as epoch_utc,
    cast(CREATION_DATE as timestamp)    as created_at_utc,

    -- identificación tal como venía en esa publicación
    OBJECT_NAME                         as object_name,
    OBJECT_ID                           as intl_designator,
    OBJECT_TYPE                         as object_type,
    RCS_SIZE                            as rcs_size,

    -- elementos orbitales medios (SGP4)
    cast(MEAN_MOTION as double)         as mean_motion_rev_day,
    cast(ECCENTRICITY as double)        as eccentricity,
    cast(INCLINATION as double)         as inclination_deg,
    cast(RA_OF_ASC_NODE as double)      as raan_deg,
    cast(ARG_OF_PERICENTER as double)   as arg_of_perigee_deg,
    cast(MEAN_ANOMALY as double)        as mean_anomaly_deg,
    cast(BSTAR as double)               as bstar,
    cast(MEAN_MOTION_DOT as double)     as mean_motion_dot,
    cast(MEAN_MOTION_DDOT as double)    as mean_motion_ddot,
    cast(ELEMENT_SET_NO as integer)     as element_set_no,
    cast(REV_AT_EPOCH as integer)       as rev_at_epoch,

    -- derivados que ya calcula Space-Track
    cast(SEMIMAJOR_AXIS as double)      as semi_major_axis_published_km,
    cast(PERIOD as double)              as period_min,
    cast(APOAPSIS as double)            as apoapsis_alt_km,
    cast(PERIAPSIS as double)           as periapsis_alt_km,

    -- cabecera: siempre debería ser igual; se testea y no pasa a silver
    CENTER_NAME                         as center_name,
    REF_FRAME                           as ref_frame,
    TIME_SYSTEM                         as time_system,
    MEAN_ELEMENT_THEORY                 as mean_element_theory,

    -- auditoría
    cast(substr(CREATION_DATE,1,10) as date)   as _creation_day,
    cast(_ingested_at as timestamptz)   as _ingested_at

from source
