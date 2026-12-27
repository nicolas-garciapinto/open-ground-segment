-- Every fleet satellite must be in the LAST catalogue snapshot, not just in some past one: a satellite
-- that drops out of the answer would keep its old version as current, and nothing else would notice.
with latest as (
    select norad_cat_id
    from {{ ref('stg_spacetrack__satcat') }}
    where snapshot_date = (select max(snapshot_date) from {{ ref('stg_spacetrack__satcat') }})
)

select fleet.norad_cat_id, fleet.fleet_name
from {{ ref('fleet') }} as fleet
left join latest
    on latest.norad_cat_id = fleet.norad_cat_id
where latest.norad_cat_id is null
