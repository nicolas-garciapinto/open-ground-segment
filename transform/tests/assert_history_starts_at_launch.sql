-- The history of every satellite must start at its launch. A late start means its beginning was never requested.
-- Limit: 30 days. A warning, not an error: for some objects the source itself starts late (e.g. released from
-- another spacecraft long after the launch).
{{ config(severity='warn') }}

with first_observation as (
    select norad_cat_id, min(epoch_utc) as first_epoch_utc
    from {{ ref('fct_orbit_observation') }}
    group by norad_cat_id
)

select satellite.norad_cat_id, satellite.fleet_name, satellite.launch_date, first_observation.first_epoch_utc
from {{ ref('dim_satellite') }} as satellite
left join first_observation
    on first_observation.norad_cat_id = satellite.norad_cat_id
where first_observation.first_epoch_utc is null
   or first_observation.first_epoch_utc > satellite.launch_date + interval 30 day
