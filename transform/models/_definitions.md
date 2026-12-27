{# Semantic layer: every measure is defined ONCE here and referenced with doc('...') from the .yml files, which add the unit.
   dbt writes the definitions as comments in DuckDB (persist_docs) and, with the units, in gold_core.semantic_column. #}

{% docs norad_cat_id %}
NORAD catalogue number. Assigned once to every tracked object and never changes: it is the satellite's key. Names are attributes and can change.
{% enddocs %}

{% docs fleet_name %}
Our normalised name for the satellite. The catalogue's own naming is inconsistent (e.g. "SENTINEL 1A" vs "SENTINEL-1D").
{% enddocs %}

{% docs mission %}
Mission or constellation the satellite belongs to (e.g. Sentinel-2). Satellites of the same mission share an orbit.
{% enddocs %}

{% docs program %}
Programme that runs the mission (e.g. Copernicus).
{% enddocs %}

{% docs sensor %}
Main instrument of the mission, in a few words.
{% enddocs %}

{% docs catalog_name %}
Name in the Space-Track catalogue. Not uniform between satellites, and it can change.
{% enddocs %}

{% docs intl_designator %}
International designator: launch year, launch number of that year and piece (e.g. 2014-016A).
{% enddocs %}

{% docs country_code %}
Owner of the satellite, as coded by the Space-Track catalogue.
{% enddocs %}

{% docs launch_site %}
Launch site, as coded by the Space-Track catalogue.
{% enddocs %}

{% docs launch_date %}
Launch date (UTC).
{% enddocs %}

{% docs decay_date %}
Date of re-entry. Null while the satellite is in orbit.
{% enddocs %}

{% docs is_in_orbit %}
True while the catalogue has no re-entry date. It says nothing about the satellite being operational.
{% enddocs %}

{% docs gp_id %}
Space-Track's identifier of one publication of an element set.
{% enddocs %}

{% docs epoch_utc %}
Valid time: the instant the element set describes (UTC). An element set is a fit of the orbit around this instant; its accuracy degrades as you move away from it.
{% enddocs %}

{% docs observation_epoch_utc %}
Reference epoch of the observation (UTC). Space-Track sometimes republishes the same observation with an epoch that differs by milliseconds and nearly identical elements (seen: up to 0.2 s). Epochs closer than 60 s to the previous one are grouped as one observation; this column is the earliest epoch of the group, and versions are counted per observation.
{% enddocs %}

{% docs version_number %}
Order of publication of this version within its observation: 1 is the first one published.
{% enddocs %}

{% docs is_latest_version %}
True for the last version published of each observation, with everything published until today. It is not what was known at a past instant.
{% enddocs %}

{% docs published_at_utc %}
Transaction time: when Space-Track published the element set (UTC; CREATION_DATE in the source). Nothing published after an instant T was known at T.
{% enddocs %}

{% docs publication_lag_hours %}
Hours between the epoch and its publication (published_at_utc − epoch_utc). The minimum delay with which this data can reach any monitoring.
{% enddocs %}

{% docs semi_major_axis_km %}
Semi-major axis of the mean orbit, in km. Computed from the mean motion with Kepler's third law (a = (μ/n²)^⅓, μ = 398600.4418 km³/s²). We derive it from the mean motion, the primary measurement published with 8 decimals, because the semi-major axis published by Space-Track is rounded to the metre.
{% enddocs %}

{% docs mean_motion_rev_day %}
Revolutions per day of the mean orbit. The primary measurement: published with 8 decimals, and the one from which size and period are derived.
{% enddocs %}

{% docs mean_altitude_km %}
Semi-major axis minus Earth's equatorial radius (6378.137 km), in km. A single number for "how high" the orbit is, comparable over time and between satellites. It is not the altitude above the ground point below the satellite, which varies along the orbit and with latitude.
{% enddocs %}

{% docs perigee_altitude_km %}
Altitude of the lowest point of the orbit above Earth's equatorial radius (6378.137 km), in km: a·(1 − e) − R. Derived from our semi-major axis and the eccentricity of the mean orbit, not taken from the value published.
{% enddocs %}

{% docs apogee_altitude_km %}
Altitude of the highest point of the orbit above Earth's equatorial radius (6378.137 km), in km: a·(1 + e) − R. Derived from our semi-major axis and the eccentricity of the mean orbit, not taken from the value published.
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

{% docs arg_of_perigee_deg %}
Angle from the ascending node to the perigee, along the orbit, in degrees. Poorly determined when the orbit is nearly circular.
{% enddocs %}

{% docs mean_anomaly_deg %}
Position of the satellite along the orbit at the epoch, in degrees from the perigee, as if it moved at constant speed.
{% enddocs %}

{% docs period_min %}
Time to complete one orbit, in minutes: 1440 divided by the mean motion.
{% enddocs %}

{% docs bstar %}
SGP4 drag term fitted by Space-Track for each element set (units of 1/Earth radius). It captures how strongly the atmosphere brakes the object; it is a fitted parameter, not a direct measurement, and it absorbs other unmodelled effects.
{% enddocs %}

{% docs mean_motion_dot %}
First derivative of the mean motion, as published in the element set (by the convention of the TLE format, half of the derivative). SGP4 does not use it to propagate.
{% enddocs %}

{% docs mean_motion_ddot %}
Second derivative of the mean motion, as published in the element set (by the convention of the TLE format, a sixth of the derivative). SGP4 does not use it to propagate, and it is almost always 0.
{% enddocs %}

{% docs element_set_no %}
Element set counter kept by the source. It restarts and repeats: it does not identify the row.
{% enddocs %}

{% docs rev_at_epoch %}
Revolutions completed since launch, as counted by the source.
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
Most recent publication time among the satellite's observations: when Space-Track last published anything new about it.
{% enddocs %}
