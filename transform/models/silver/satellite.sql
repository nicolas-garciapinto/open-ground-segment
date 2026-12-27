-- Satellite entity, versioned (SCD2). One row per satellite and version of its catalogue record.
-- Every satellite in bronze is here: which ones we monitor is decided in gold (dim_satellite).
-- Rebuilt whole from the daily snapshots in bronze: dropping the database and building again gives the same history.
with snapshots as (
    select
        *,
        -- fingerprint of the versioned attributes: if any of them changes, a new version starts
        md5(concat_ws('|',
            catalog_name, intl_designator, object_type, country_code, launch_site,
            coalesce(cast(launch_date as varchar), ''),
            coalesce(cast(decay_date as varchar), '')
        )) as attributes_hash
    from {{ ref('stg_spacetrack__satcat') }}
),

changes as (
    -- the first snapshot of each stretch without changes
    select *
    from snapshots
    qualify attributes_hash is distinct from
        lag(attributes_hash) over (partition by norad_cat_id order by snapshot_date)
),

versions as (
    select
        *,
        snapshot_date                                                                   as valid_from_date,
        lead(snapshot_date) over (partition by norad_cat_id order by snapshot_date)     as valid_to_date
    from changes
)

select
    norad_cat_id,
    valid_from_date,
    valid_to_date,
    valid_to_date is null    as is_current,

    catalog_name,
    intl_designator,
    object_type,
    country_code,
    launch_site,
    launch_date,
    decay_date,
    decay_date is null       as is_in_orbit
from versions
