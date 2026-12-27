-- Current picture of the fleet: one row per satellite, with its profile and its latest observation.
-- Not a fact: a wide view over the dimensional model. No windows or precomputed aggregates.
with last_observation as (
    select
        *,
        max(published_at_utc) over (partition by norad_cat_id) as last_published_at_utc
    from {{ ref('fct_orbit_observation') }}
    qualify row_number() over (partition by norad_cat_id order by epoch_utc desc) = 1
)

select
    -- profile
    satellite.norad_cat_id,
    satellite.fleet_name,
    satellite.catalog_name,
    satellite.intl_designator,
    mission.program,
    satellite.mission,
    mission.sensor,
    satellite.country_code,
    satellite.launch_site,
    satellite.launch_date,
    satellite.is_in_orbit,
    satellite.notes,

    -- freshness
    last_observation.epoch_utc                  as last_epoch_utc,
    last_observation.last_published_at_utc,

    -- orbit in the latest observation
    last_observation.mean_altitude_km,
    last_observation.perigee_altitude_km,
    last_observation.apogee_altitude_km,
    last_observation.inclination_deg,
    last_observation.eccentricity,
    last_observation.period_min,
    last_observation.bstar
from {{ ref('dim_satellite') }} as satellite
left join {{ ref('dim_mission') }} as mission
    on mission.mission = satellite.mission
left join last_observation
    on last_observation.norad_cat_id = satellite.norad_cat_id
