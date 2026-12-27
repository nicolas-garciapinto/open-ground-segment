-- One row per publication of an orbital element set (every version).
-- Grouping republications and numbering versions stays in silver: it answers "is this the same observation?",
-- which is the identity of the entity, not a use case.
with elements as (
    select
        *,
        -- from the primary measurement (mean motion, 8 decimals); the published one only reaches the metre
        pow(
            {{ var('mu_km3_s2') }} / pow(mean_motion_rev_day * 2 * pi() / 86400, 2),
            1.0 / 3
        ) as semi_major_axis_km
    from {{ ref('stg_spacetrack__gp_history') }}
),

-- Space-Track sometimes republishes the same observation with an epoch that moves slightly (usually by milliseconds)
-- and nearly identical elements. Epochs closer than epoch_merge_tolerance_s to the previous one are grouped:
-- each group is ONE observation with several versions.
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
    -- Anomaly: published BEFORE its epoch, so it cannot be an observation of the past.
    -- Seen only in Landsat 8 (2013, 2016-2017); predicted orbits? Kept and flagged; gold does not use it.
    published_at_utc < epoch_utc                                                as is_published_before_epoch,

    -- versions of one observation (corrections and republications)
    row_number() over (
        partition by norad_cat_id, observation_epoch_utc order by published_at_utc, gp_id
    )                                                                           as version_number,
    row_number() over (
        partition by norad_cat_id, observation_epoch_utc order by published_at_utc desc, gp_id desc
    ) = 1                                                                       as is_latest_version,

    -- elements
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

    -- physical derivations
    semi_major_axis_km,
    semi_major_axis_km - {{ var('earth_radius_km') }}                           as mean_altitude_km,
    semi_major_axis_km * (1 - eccentricity) - {{ var('earth_radius_km') }}      as perigee_altitude_km,
    semi_major_axis_km * (1 + eccentricity) - {{ var('earth_radius_km') }}      as apogee_altitude_km,
    1440 / mean_motion_rev_day                                                  as period_min,
    semi_major_axis_published_km,

    -- context of that publication (this is where it stays that 100690 was called FLEX)
    object_name                                                                 as object_name_at_publication

from versioned
