# Manoeuvres: taxonomy and catalogue specification

What manoeuvres a satellite does, what trace each one leaves in public orbital elements, and how the future catalogue will find them.
The catalogue does not exist yet: this is a draft of its specification. Why it matters is in [research-direction.md](research-direction.md).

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
- **Gaps in the data:** a manoeuvre inside a gap is visible, but not its date. The cadence goes from four element sets a day to none in ten days.
- **The natural drift of the plane:** J2 turns it, and the Sun and the Moon move the inclination. Only what is left after removing it counts.
- **Identity changes:** in the first days after a double launch, a NORAD number may carry the elements of the other satellite (FLEX and Sentinel-3C).

And the opposite: **manoeuvres that look like nothing.** The smallest ones stay below the noise, so there will always be a detection limit. It has to be measured, not assumed.

## Methods in the literature

| Family | Idea | Strength | Weakness |
|---|---|---|---|
| **1 · Time series of one element** | Follow the semi-major axis or the inclination and flag the jumps that leave the local trend | Simple, cheap, easy to explain | The trend and the noise of each satellite have to be modelled well |
| **2 · Consistency by propagation** | Propagate one element set to the epoch of the next with SGP4 and measure the difference | Uses the whole dynamics of the model | Depends on the model and on the threshold |
| **3 · Physics** | Gauss's or the planetary equations: which push explains the change | Besides detecting, it **characterises**: size, direction, type | More complex; needs a good detection first |
| **4 · Statistics and machine learning** | Clustering, CuSum, particle filters, neural networks | Adaptable, few manual settings | Harder to explain; needs labelled data to validate |

What the good studies share: thresholds adapted to each object, robust statistics (medians, interquartile ranges, Theil-Sen) instead of means, and **validation against satellites whose manoeuvres are known**.

### References

In reading order. For each one: which elements it looks at, how it models the natural drift, how it sets the threshold, which ground truth it uses and which metrics it reports. Those five answers are the decisions of our design.

**The basics**
1. Lemmens and Krag (ESA), *Manoeuvre detection methods for satellites in Low Earth Orbit based on Two-Line Elements and Applications*, [COSPAR 2012, slides](https://zhw-b.s3.cloud.switch.ch/aiub/COSPAR_PEDAS/Presentations_2012/PEDAS.1-0016-12_cospar_presentation_manoeuvre_detection_space_debris_170712.pdf). The reference for low orbit: families 1 and 2. The full paper, *J. Guid. Control Dyn.* 37 (2014) 860–868, is behind a paywall and is the most important reading.
2. Ghosh, *Space Event Detection via Robust Time Series Forecasting*, [AAS 16-303](https://www.agi.com/getmedia/dbccd490-9c81-4069-a0ad-ca73b576f42d/Space-Event-Detection-Via-Robust-Time-Series-Forecasting.pdf). Family 1, made robust against bad element sets. Close to what we tried on 90 days of data.
3. Shorten et al., *Wide-scale Monitoring of Satellite Lifetimes: Pitfalls and a Benchmark Dataset*, [2022](https://arxiv.org/abs/2212.08662). The traps of using public elements at scale; each one can become a test. Its open benchmark has 15 satellites with their manoeuvres, **Sentinel-3A, 3B and 6A among them**.

**Methods to compare with**

4. Mukundan and Wang, *Simplified Approach to Detect Satellite Maneuvers Using TLE Data and Simplified Perturbation Model Utilizing Orbital Element Variation*, [Applied Sciences, 2021](https://mdpi.com/2076-3417/11/21/10181). Family 2, on TOPEX/Poseidon and Envisat. It claims to detect manoeuvres of a few cm/s.
5. Lim and Colombo, *Manoeuvre identification and characterisation from Two Line Elements*, [ESA, 2025](https://conference.sdo.esoc.esa.int/proceedings/sdc9/paper/241/SDC9-paper241.pdf). Family 3, on Envisat. Continued in *Impulsive manoeuvre reconstruction from public orbit data*, [2026](https://re.public.polimi.it/retrieve/26a93d62-c49c-453d-9970-4e279aef44c0/LIMYC01-26.pdf), with real orbits of **Sentinel-3A**.
6. Franzblau et al., *Detection of Satellite Maneuvers in Earth and Cislunar Orbits using Adaptive CuSum Methods*, [preprint](https://engrxiv.org/preprint/download/7254/11997/10430). Family 4, on the semi-major axis of six satellites in low orbit: 399 of 412 manoeuvres detected (97 %), and 49 of 51 in **Sentinel-3A**.
7. Mounier, *AACOS: Automatic Analysis of Spatial Object Catalog*, [ESA, 2021](https://conference.sdo.esoc.esa.int/proceedings/sdc8/paper/268/SDC8-paper268.pdf). A generic method on 13 satellites, **Sentinel-3A and 3B** among them: recall 86 %, precision 78 %, with 5 days of tolerance in the date.

**Noise of the elements**

8. Geul, Mooij and Noomen, *TLE uncertainty estimation using robust weighted differencing*, [Advances in Space Research, 2015](https://repository.tudelft.nl/record/uuid:ed3f06c8-628c-46e4-8cf0-eee98f364653). The error of public elements from the elements alone: the base for the noise of each satellite.
9. Flohrer et al., *Improving ESA's Collision Risk Estimates by an Assessment of the TLE Orbit Errors of the US SSN Catalogue*, [ESA, 2009](https://conference.sdo.esoc.esa.int/proceedings/sdc5/paper/111/SDC5-paper111.pdf). How good they are, by type of orbit.

**To go further**
- Bai et al., *Mining Two-Line Element Data to Detect Orbital Maneuver*, [IEEE Access, 2019](https://doaj.org/article/1e28fdf9ab65472d941ae4f74ec5d51f): clustering.
- Shorten et al., *Optimal Proposal Particle Filters for Detecting Anomalies and Manoeuvres from Two Line Element Data*, [2023](https://arxiv.org/abs/2312.02460).
- Geostationary orbit, where the problem changes: Decoto and Loerch, [AMOS 2015](https://amostech.com/TechnicalPapers/2015/SSA/Decoto.pdf); Ngo and Yanez (CNES), in-plane manoeuvres, [ESA, 2021](https://conference.sdo.esoc.esa.int/proceedings/sdc8/paper/57/SDC8-paper57.pdf).

## Ground truth

Many operators do not publish their manoeuvres, but some do, and five satellites of our fleet are among them:

| Source | What it gives | Satellites of the fleet |
|---|---|---|
| [International DORIS Service](https://ids-doris.org/resources/technical-documents.html), files `*man.txt` | Start, end, duration and Δv in three directions of every manoeuvre since launch, still updated in December 2026 | Sentinel-3A, 3B, 3C, 6A and 6B |
| [Copernicus notices](https://collgs.esa.int/category/news/mission-news/) | Planned manoeuvres of Sentinel-3, with date and time | Sentinel-3A, 3B |
| `transform/seeds/known_events.csv` | Campaigns, retirements and orbit acquisitions, with official source | 1A, 1B, 1C, 3C, 6B |
| Precise orbits of Copernicus | The real orbit, to deduce the manoeuvres | Sentinels **[to verify which]** |

The DORIS files are the best reference we have: Δv included, they allow measuring the detection limit and not only counting hits. They are not loaded; the terms of use are **[to verify]**.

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

### How it decides

> **Draft, pending the readings above.** None of this is decided or built.

1. **Trend.** Family 1 as the core, because it can be explained: series of the mean semi-major axis (derived from the mean motion) and of the inclination, per satellite, removing the local trend as in [Measuring noise and drag](#measuring-noise-and-drag).
2. **Candidate.** An observation where some element jumps more than *k* times the noise of that satellite.
3. **Confirmed.** The following element sets keep the change. That separates a manoeuvre from an isolated bad set.
4. **Merged.** Candidates less than *N* hours apart are one event (burns in several parts and later rebounds).
5. **Characterised.** Family 3 on the confirmed jump: Δv and direction, in or out of the plane, with Gauss's equations. The type comes from there and from the phase of life.
6. **Confidence.** High if the jump is large against the noise and well confirmed; low at the limit, or next to a data gap.

*k* and *N* are calibrated with the history, not chosen by eye.

### How it is validated
- Against the [ground truth](#ground-truth), satellite by satellite: precision, recall and error in the date.
- **Measured detection limit** of each satellite: the smallest change it sees reliably.
- On the public benchmark, to compare with published methods.

What sets it apart is not the method, which exists. It is being open, reproducible, validated per satellite and part of a platform anyone can run.

### What is still missing
1. The changes of eccentricity, inclination and node between observations (today only Δa is derived).
2. The noise of each satellite over the whole history.
3. A model of the expected fall by drag, from space weather.

## Open questions
- Are there conjunction messages (`cdm_public` in Space-Track) for our satellites? It is available with a basic account, but it only has the public subset and its query limit is strict **[to verify]**. One query filtered by the fleet would tell. Without it, `collision_avoidance_candidate` can only be a suspicion from the shape.
- Does the noise of the elements change over the years, or with solar activity?
- Can the fine control of Sentinel-1 be seen with public elements, or is it below the noise? A first measure says it is below ([findings.md](findings.md)).
