-- La versión vigente de cada satélite: una fila por satélite.
select
    norad_cat_id,
    fleet_name,
    catalog_name,
    intl_designator,
    program,
    mission,
    sensor,
    object_type,
    country_code,
    launch_site,
    launch_date,
    decay_date,
    is_in_orbit,
    notes,
    valid_from as catalog_version_since
from {{ ref('satellite') }}
where is_current
