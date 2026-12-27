-- Contract on units: the semi-major axis we compute with Kepler's third law from the mean motion must match the one
-- Space-Track publishes, which only reaches the metre.
-- Tolerance: 1 m. If it fails, we have misread a unit or the gravitational constant has changed.
-- Older publications carry a systematic offset of some metres in the published value. Ours does not depend on it,
-- so the contract is checked from 2016 on.
select gp_id, semi_major_axis_km, semi_major_axis_published_km
from {{ ref('orbital_elements') }}
where abs(semi_major_axis_km - semi_major_axis_published_km) > 0.001
  and published_at_utc >= '2016-01-01'
