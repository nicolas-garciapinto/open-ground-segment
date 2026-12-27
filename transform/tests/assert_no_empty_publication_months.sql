-- No month without publications between the first and the last one of each satellite: it would be a request
-- that came back empty. A warning, not an error: the source can also lose track of an object for weeks.
{{ config(severity='warn') }}

with published as (
    select distinct
        norad_cat_id,
        date_trunc('month', published_at_utc) as publication_month
    from {{ ref('orbital_elements') }}
),

with_previous as (
    select
        norad_cat_id,
        publication_month,
        lag(publication_month) over (partition by norad_cat_id order by publication_month) as previous_month
    from published
)

select *
from with_previous
where publication_month > previous_month + interval 1 month
