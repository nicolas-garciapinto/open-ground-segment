-- Contract: our perigee and apogee, derived from the mean motion and the eccentricity, are the ones Space-Track
-- publishes. If it fails, they are not altitudes over the equator, or the two are swapped.
-- Limit: 100 m, for any orbit: it only leaves room for the source's rounding, its slightly different Earth radius
-- and the offset of its older semi-major axes.
select
    elements.gp_id,
    elements.perigee_altitude_km,
    published.perigee_altitude_published_km,
    elements.apogee_altitude_km,
    published.apogee_altitude_published_km
from {{ ref('orbital_elements') }} as elements
inner join {{ ref('stg_spacetrack__gp_history') }} as published
    on published.gp_id = elements.gp_id
where abs(elements.perigee_altitude_km - published.perigee_altitude_published_km) > 0.1
   or abs(elements.apogee_altitude_km - published.apogee_altitude_published_km) > 0.1
