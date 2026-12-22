-- Foto actual de la flota: una fila por satélite, con su ficha y su último juego de elementos.
-- Sin ventanas ni agregados precalculados: lo que dependa de un periodo se calcula en el cuadro de mando.
with satellite as (
    select * from {{ ref('satellite_current') }}
),

last_elements as (
    select *
    from {{ ref('orbital_elements_latest') }}
    qualify row_number() over (partition by norad_cat_id order by epoch_utc desc) = 1
),

last_publication as (
    select norad_cat_id, max(created_at_utc) as last_published_at_utc
    from {{ ref('orbital_elements_latest') }}
    group by norad_cat_id
)

select
    -- ficha
    satellite.norad_cat_id,
    satellite.fleet_name,
    satellite.catalog_name,
    satellite.intl_designator,
    satellite.program,
    satellite.mission,
    satellite.sensor,
    satellite.country_code,
    satellite.launch_site,
    satellite.launch_date,
    satellite.is_in_orbit,
    satellite.notes,

    -- frescura del dato
    last_elements.epoch_utc                  as last_epoch_utc,
    last_publication.last_published_at_utc,

    -- órbita en el último juego
    last_elements.mean_altitude_km,
    last_elements.periapsis_alt_km,
    last_elements.apoapsis_alt_km,
    last_elements.inclination_deg,
    last_elements.eccentricity,
    last_elements.period_min,
    last_elements.bstar

from satellite
left join last_elements
    on last_elements.norad_cat_id = satellite.norad_cat_id
left join last_publication
    on last_publication.norad_cat_id = satellite.norad_cat_id
