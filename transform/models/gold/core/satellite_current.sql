-- La versión vigente de cada satélite: una fila por satélite.
select
    * exclude (valid_to, is_current, attributes_hash),
    date_diff('day', launch_date, current_date) / 365.25 as age_years
from {{ ref('satellite') }}
where is_current
