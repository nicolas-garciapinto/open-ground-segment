-- Entidad satélite, versionada (SCD2). Una fila por satélite y versión de su ficha de catálogo.
-- Se reconstruye entera desde las fotos diarias del bronce: borrar la base y volver a construir da la misma historia.
with snapshots as (
    select
        *,
        -- huella de los atributos que versionamos: si cambia cualquiera, nace una versión nueva
        md5(concat_ws('|',
            catalog_name, intl_designator, object_type, country_code, launch_site,
            coalesce(cast(launch_date as varchar), ''),
            coalesce(cast(decay_date as varchar), '')
        )) as attributes_hash
    from {{ ref('stg_spacetrack__satcat') }}
),

changes as (
    -- nos quedamos con la primera foto de cada tramo sin cambios
    select *
    from snapshots
    qualify attributes_hash is distinct from
        lag(attributes_hash) over (partition by norad_cat_id order by snapshot_date)
),

versions as (
    select
        *,
        snapshot_date                                                                   as valid_from,
        lead(snapshot_date) over (partition by norad_cat_id order by snapshot_date)     as valid_to
    from changes
)

select
    versions.norad_cat_id,
    versions.valid_from,
    versions.valid_to,                       -- exclusivo; nulo = versión vigente
    versions.valid_to is null                as is_current,

    -- atributos versionados (catálogo de Space-Track)
    versions.catalog_name,
    versions.intl_designator,
    versions.object_type,
    versions.country_code,
    versions.launch_site,
    versions.launch_date,
    versions.decay_date,
    versions.decay_date is null              as is_in_orbit,

    -- atributos de la flota (su historia la guarda git, no se versionan aquí)
    fleet.fleet_name,
    fleet.program,
    fleet.mission,
    fleet.sensor,
    fleet.notes,

    versions.attributes_hash
from versions
inner join {{ ref('fleet') }} as fleet
    on fleet.norad_cat_id = versions.norad_cat_id
