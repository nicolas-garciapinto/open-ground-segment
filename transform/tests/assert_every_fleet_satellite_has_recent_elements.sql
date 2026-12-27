-- The silent failure we already had: loading 7 of 16 satellites without noticing.
-- Every satellite in orbit must have publications in the 3 days before the last one loaded.
with last_load as (
    select max(published_at_utc) as last_published_at_utc from {{ ref('fct_orbit_observation') }}
),

recent as (
    select distinct norad_cat_id
    from {{ ref('fct_orbit_observation') }}
    where published_at_utc >= (select last_published_at_utc from last_load) - interval 3 day
)

select satellite.norad_cat_id, satellite.fleet_name
from {{ ref('dim_satellite') }} as satellite
left join recent
    on recent.norad_cat_id = satellite.norad_cat_id
where satellite.is_in_orbit
  and recent.norad_cat_id is null
