-- El fallo silencioso que ya tuvimos: traer 7 de 16 satélites sin enterarnos.
-- Cada satélite en órbita debe tener publicaciones en los 3 días anteriores a la última publicación cargada.
with last_load as (
    select max(created_at_utc) as max_created from {{ ref('orbital_elements') }}
),

recent as (
    select norad_cat_id, count(*) as n
    from {{ ref('orbital_elements') }}, last_load
    where created_at_utc >= max_created - interval 3 day
    group by norad_cat_id
)

select satellite.norad_cat_id, satellite.fleet_name
from {{ ref('satellite') }} as satellite
left join recent using (norad_cat_id)
where satellite.is_current and satellite.is_in_orbit and coalesce(recent.n, 0) = 0
