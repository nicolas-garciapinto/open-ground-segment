{# Capa semántica: cada medida se define UNA vez aquí y se referencia con doc('...') desde los .yml.
   dbt las escribe como comentarios en DuckDB (persist_docs), y desde ahí las lee el cuadro de mando. #}

{% docs norad_cat_id %}
NORAD catalogue number. Assigned once to every tracked object and never changes: it is the satellite's key. Names are attributes and can change.
{% enddocs %}

{% docs fleet_name %}
Our normalised name for the satellite. The catalogue's own naming is inconsistent (e.g. "SENTINEL 1A" vs "SENTINEL-1D").
{% enddocs %}

{% docs mission %}
Mission or constellation the satellite belongs to (e.g. Sentinel-2). Satellites of the same mission share an orbit.
{% enddocs %}

{% docs epoch_utc %}
Valid time: the instant the element set describes (UTC). An element set is a fit of the orbit around this instant; its accuracy degrades as you move away from it.
{% enddocs %}

{% docs observation_epoch_utc %}
Reference epoch of the observation (UTC). Space-Track sometimes republishes the same observation with an epoch that differs by milliseconds and nearly identical elements (seen: up to 0.2 s). Epochs closer than 60 s to the previous one are grouped as one observation; this column is the earliest epoch of the group, and versions are counted per observation.
{% enddocs %}

{% docs created_at_utc %}
Transaction time: when Space-Track published the element set (UTC). Only data with created_at_utc ≤ T was known at instant T.
{% enddocs %}

{% docs publication_lag_hours %}
Hours between the epoch and its publication (created_at_utc − epoch_utc). The minimum delay with which this data can reach any monitoring.
{% enddocs %}

{% docs semi_major_axis_km %}
Semi-major axis of the mean orbit, in km. Computed from the mean motion with Kepler's third law (a = (μ/n²)^⅓, μ = 398600.4418 km³/s²). We derive it from the mean motion, the primary measurement published with 8 decimals, because the semi-major axis published by Space-Track is rounded to the metre.
{% enddocs %}

{% docs mean_altitude_km %}
Semi-major axis minus Earth's equatorial radius (6378.137 km), in km. A single number for "how high" the orbit is, comparable over time and between satellites. It is not the altitude above the ground point below the satellite, which varies along the orbit and with latitude.
{% enddocs %}

{% docs periapsis_alt_km %}
Altitude of the lowest point of the orbit (perigee) above the equatorial radius, in km, as published by Space-Track.
{% enddocs %}

{% docs apoapsis_alt_km %}
Altitude of the highest point of the orbit (apogee) above the equatorial radius, in km, as published by Space-Track.
{% enddocs %}

{% docs inclination_deg %}
Angle between the orbital plane and the equator, in degrees. Above 90° the orbit is retrograde; sun-synchronous orbits sit around 98°.
{% enddocs %}

{% docs eccentricity %}
Shape of the orbit: 0 is a perfect circle. Earth-observation satellites are nearly circular (around 0.0001–0.001).
{% enddocs %}

{% docs raan_deg %}
Right ascension of the ascending node, in degrees: the orientation of the orbital plane in space. In sun-synchronous orbits it rotates about +0.9856°/day, following the Sun.
{% enddocs %}

{% docs period_min %}
Time to complete one orbit, in minutes, as published by Space-Track.
{% enddocs %}

{% docs bstar %}
SGP4 drag term fitted by Space-Track for each element set (units of 1/Earth radius). It captures how strongly the atmosphere brakes the object; it is a fitted parameter, not a direct measurement, and it absorbs other unmodelled effects.
{% enddocs %}

{% docs previous_epoch_utc %}
Epoch of the previous element set of the same satellite (latest published versions only).
{% enddocs %}

{% docs delta_t_hours %}
Hours between this epoch and the previous observation of the same satellite, with sub-second precision.
{% enddocs %}

{% docs delta_a_m %}
Change of the semi-major axis since the previous epoch, in metres. Negative and small most of the time (atmospheric drag); positive and large when the engine fires. Includes the estimation noise of both element sets (a few metres). Raw measurement: no smoothing, no thresholds.
{% enddocs %}

{% docs delta_a_rate_m_per_day %}
delta_a_m divided by delta_t, in metres per day. Over short intervals it is dominated by estimation noise; it is not a drag estimate by itself.
{% enddocs %}

{% docs delta_v_equivalent_cm_s %}
Velocity change that a single tangential impulse would need to produce delta_a_m on a near-circular orbit: Δv ≈ v·Δa/(2a), in cm/s. "Equivalent" because, if both drag and a burn happened between the two epochs, it mixes them. Over a drag-only interval it is the Δv the atmosphere removed.
{% enddocs %}

{% docs last_epoch_utc %}
Epoch of the most recent element set available for the satellite.
{% enddocs %}

{% docs last_published_at_utc %}
Most recent publication time among the satellite's element sets: when we last received anything about it.
{% enddocs %}
