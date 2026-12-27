-- Orbit observations of the fleet: one row per satellite and observation, in its latest published version.
-- Only arithmetic between consecutive observations of the same satellite: no rules, no labels.
-- To reproduce what was known at a past moment, use silver.orbital_elements.
{{ config(materialized='table') }}

with elements as (
    select *
    from {{ ref('orbital_elements') }}
    where is_latest_version
      and not is_published_before_epoch
      and norad_cat_id in (select norad_cat_id from {{ ref('dim_satellite') }})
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
    -- keys
    gp_id,
    norad_cat_id,
    cast(epoch_utc as date)                                                         as epoch_day_utc,
    cast(published_at_utc as date)                                                  as published_day_utc,

    -- time
    epoch_utc,
    published_at_utc,
    publication_lag_hours,
    previous_epoch_utc,
    delta_t_hours,

    -- element set, as SGP4 needs it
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

    -- orbit at this epoch
    semi_major_axis_km,
    mean_altitude_km,
    perigee_altitude_km,
    apogee_altitude_km,
    period_min,

    -- change since the previous observation
    delta_a_m,
    delta_a_m / (delta_t_hours / 24)                                                as delta_a_rate_m_per_day,
    circular_velocity_m_s * delta_a_m / (2 * semi_major_axis_km * 1000) * 100       as delta_v_equivalent_cm_s
from measured
