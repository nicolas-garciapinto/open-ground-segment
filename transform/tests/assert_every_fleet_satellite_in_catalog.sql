-- Cada satélite de la flota debe tener una versión vigente en el catálogo.
-- Si falla: el NORAD de fleet.csv está mal o la ingesta del catálogo no lo trajo.
select fleet.norad_cat_id, fleet.fleet_name
from {{ ref('fleet') }} as fleet
left join {{ ref('satellite') }} as satellite
    on satellite.norad_cat_id = fleet.norad_cat_id
   and satellite.is_current
where satellite.norad_cat_id is null
