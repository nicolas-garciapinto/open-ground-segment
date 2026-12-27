-- One row per mission: what its satellites share.
select
    mission,
    program,
    sensor
from {{ ref('missions') }}
