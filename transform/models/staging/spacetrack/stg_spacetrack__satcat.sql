with source as (
    select * from {{ source('spacetrack', 'satcat') }}
)

select
    cast(NORAD_CAT_ID as integer)       as norad_cat_id,
    SATNAME                             as catalog_name,
    INTLDES                             as intl_designator,
    OBJECT_TYPE                         as object_type,
    COUNTRY                             as country_code,
    SITE                                as launch_site,
    cast(LAUNCH as date)                as launch_date,
    -- cast, not try_cast: a date in another format has to fail, not leave the satellite "in orbit"
    cast(nullif(cast(DECAY as varchar), '') as date) as decay_date,
    cast(snapshot_date as date)         as snapshot_date,
    cast(_ingested_at as timestamptz)   as _ingested_at
from source
