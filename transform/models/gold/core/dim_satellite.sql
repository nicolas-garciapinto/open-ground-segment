-- The satellites of the fleet: one row each, with the current version of their catalogue record.
-- Being in the fleet seed is what gives a satellite access to gold.
select
    fleet.norad_cat_id,
    fleet.fleet_name,
    fleet.mission,
    satellite.catalog_name,
    satellite.intl_designator,
    satellite.country_code,
    satellite.launch_site,
    satellite.launch_date,
    satellite.decay_date,
    satellite.is_in_orbit,
    fleet.notes
from {{ ref('fleet') }} as fleet
inner join {{ ref('satellite') }} as satellite
    on satellite.norad_cat_id = fleet.norad_cat_id
   and satellite.is_current
