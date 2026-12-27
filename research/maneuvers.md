# Manoeuvres: taxonomy and catalogue specification

What manoeuvres a satellite does, what trace each one leaves in public orbital elements, and how the future catalogue will find them.
The catalogue does not exist yet: this is a draft of its specification.

## The physics in one table

A burn changes the velocity in one direction. Which elements change depends on **the direction** of the push and on **where** in the orbit it happens (Gauss's equations, in words):

| Direction of the push | Where | What changes most | Trace in our data |
|---|---|---|---|
| Along the track (forward or backward) | anywhere | **semi-major axis** (altitude, period) | jump in Δa; Δv ≈ v·Δa/(2a) |
| Along the track | chosen point | eccentricity and perigee, besides the semi-major axis | changes in `eccentricity` and `arg_of_perigee_deg` |
| Radial (outwards or towards the Earth) | anywhere | eccentricity and perigee, hardly the semi-major axis | Δe without a visible Δa |
| Perpendicular to the plane | at the **nodes** (equator crossing) | **inclination** | jump in `inclination_deg` |
| Perpendicular to the plane | 90° from the nodes | **orientation of the plane** (RAAN) | jump in the drift of the node |

Two practical consequences:
- Looking only at the altitude **is not enough**. Inclination manoeuvres (Landsat does them, Sentinel-1A stopped in 2024) hardly move it.
- Changing the plane is expensive: a lot of Δv for a small angle. That is why those manoeuvres are rare and carefully planned.

## Types by phase of life

| Phase | Type | What for | Trace | Example |
|---|---|---|---|---|
| **Orbit acquisition** | Reaching the reference orbit | The launcher leaves the satellite near it, not exactly there; it is corrected in several steps | Large Δa steps (km, m/s), often decreasing | Sentinel-3C, since September 2026 |
| | Constellation phasing | Placing it X degrees from its twin in the same orbit | Several Δa of opposite sign, days apart (up to fall behind, down to get ahead) | Sentinel-1C, 9–23 June 2026 |
| **Operations** | Drag make-up | Recovering the altitude the atmosphere takes | Sawtooth: slow fall and positive jump | Landsat, PAZ, Sentinel-2 |
| | Inclination control | Keeping the local time (sun-synchronous orbits) | Jump in inclination, almost no Δa | Landsat ("inclination burns") |
| | Fine tube control | Interferometry | Many small burns, at the limit of the noise | Sentinel-1C/1D **[check whether they stand out from the noise]** |
| | Collision avoidance | Moving away from an object | There and back within days (Δa of opposite signs) | To be looked for in the history |
| | Constellation reconfiguration | Changing the role of a satellite (tandem, relay) | Phasing sequences, as in orbit acquisition | 1A/1C/1D in June 2026; 3A/3C/FLEX to come |
| **End of life** | Clearing the orbit | Making room for the replacements | Lowering of a few km | Sentinel-1B (2022–2024) |
| | Lowering to re-enter | Meeting the 25-year rule | Large, repeated negative steps | Sentinel-1A, steps of ~1.7 km since the end of its mission |
| | Passivation | Emptying tanks and batteries | No manoeuvre afterwards: only drag | Sentinel-1B since 2024-09-12 |

## What looks like a manoeuvre and is not

- **Estimation noise:** some metres of Δa between consecutive element sets. It has to be measured per satellite.
- **Rebound after a manoeuvre:** the first element sets after a burn are worse, because the orbit is being estimated again.
- **Isolated bad element sets:** one jump that the next set undoes (V16 in `scripts/validate_history.sql`).
- **Geomagnetic storms:** drag shoots up for hours or days and the fall accelerates. It is an anomalous fall, not a manoeuvre; space weather is there to tell them apart.
- **Identity changes:** in the first days after a double launch, a NORAD number may carry the elements of the other satellite (FLEX and Sentinel-3C).

## Measuring noise and drag

Methods tried on 90 days of data, to be reused by the catalogue:

- **Noise of each satellite.** Dispersion of Δa between observations **less than 12 hours apart**, where drag hardly acts. Use the median absolute deviation (MAD × 1.4826, the standard deviation if it were normal), which a few large jumps do not drag along. It is a measure of noise, not yet a threshold.
- **Rate of fall.** The rate between two close observations is almost all noise (`delta_a_rate_m_per_day`). To see the trend, fit a robust line (Theil-Sen: the median of the slopes between all pairs of points) to the altitude in **3-day windows**, using only pairs at least 6 hours apart and windows with at least 4 observations. It withstands one loose jump inside the window, not several.
- **Do not trust one Δa.** Compare several observations before and after the candidate, not a single pair.

## The catalogue

### Principles
- **Separate from the measurements.** A new layer in gold (`gold/maneuvers/`) that **reads** `fct_orbit_observation`. The measurements do not change; the rules live here.
- **Versioned rules.** Every event carries the version of the rule that produced it, so two versions can be compared.
- **Confidence, not truth.** Every event carries a confidence level and its evidence (the `gp_id` that support it). The *type* is inferred from the trace; the *cause* is only stated with an external source.
- **Validated against known events**, the ones in `transform/seeds/known_events.csv`.
- **No assumption about the orbit.** Thresholds come from each satellite's own noise and stable baseline.

### Grain and fields

One row per detected event.

| Field | What it is |
|---|---|
| `event_id` | Stable key: satellite + start of the window + rule version |
| `norad_cat_id` | Satellite |
| `window_start_utc`, `window_end_utc` | Between which two epochs it happened (the exact instant is not known) |
| `delta_a_m`, `delta_e`, `delta_i_deg`, `delta_raan_drift` | Change of each element across the event, once the natural evolution is removed |
| `delta_v_equivalent_cm_s` | Smallest Δv compatible with the change |
| `maneuver_type` | From the taxonomy: `drag_makeup`, `inclination_control`, `orbit_acquisition`, `phasing`, `collision_avoidance_candidate`, `orbit_lowering`, `unknown` |
| `life_phase` | `commissioning`, `operations`, `end_of_life`, from the mission sheet and the dates |
| `confidence` | `high`, `medium`, `low` |
| `evidence_gp_ids` | Element sets that support the event |
| `rule_version` | Version of the rules |
| `known_event_ref` | The known event it matches, if any |

### How it decides (v1, to be validated)
1. **Candidates:** observations where some element moves more than *k* times the noise of that satellite, once the expected fall by drag is removed.
2. **Merge:** candidates less than *N* hours apart are one event (burns in several parts and later rebounds).
3. **Type:** from which elements changed and in what proportion, plus the phase of life.
4. **Confidence:** high if the jump is large against the noise and the following observations confirm it; low at the limit, or next to a data gap.

*k* and *N* are calibrated with the history, not chosen by eye.

### What is still missing
1. The changes of eccentricity, inclination and node between observations (today only Δa is derived).
2. The noise of each satellite over the whole history.
3. A model of the expected fall by drag, from space weather.

## Open questions
- Are there conjunction messages (`cdm_public` in Space-Track) for our satellites? It is available with a basic account, but it only has the public subset and its query limit is strict **[to verify]**. One query filtered by the fleet would tell. Without it, `collision_avoidance_candidate` can only be a suspicion from the shape.
- Does the noise of the elements change over the years, or with solar activity?
- Do operators publish manoeuvre calendars? It would be the best reference.
- Can the fine control of Sentinel-1 be seen with public elements, or is it below the noise? The answer is valuable either way.
