# Research direction

What this project wants to contribute, what others have already done, and what is missing before it could be published.
Decided on 2026-12-27. Figures without a mark were checked at their source; the rest carry **[to verify]**.

## The central idea

Methods to detect manoeuvres in public orbital elements exist, but they live inside individual studies: each one with its own satellites, its own tuning and, often, no code to run.

**The contribution is to turn them into a reusable and validated engine** that detects and characterises manoeuvres of any satellite with public data, and that says how small a manoeuvre it can see.

- **The platform is the instrument.** It makes the engine practical: anyone can install it, choose satellites and reproduce the result.
- **Our fleet is the first demonstration**, not the limit of the tool.

## The thesis

> *Solar cycle 25 seen from a public fleet: what open data reveal about how Earth observation is kept in orbit.*

1. **The instrument.** An open manoeuvre catalogue, validated against what operators publish, with its measured detection limit: what it does not see is part of the result.
2. **The cause.** Storms and the solar cycle, measured by altitude.
3. **The consequence.** The effort of keeping the orbit, year by year, in a cycle stronger than forecast.
4. **The closing.** Design against reality: how long missions last and what it costs, with its uncertainty explained.

### Why this one
- Every part comes from data we already have.
- Every part has literature to compare with, and a clear gap.
- The web app becomes the instrument to explore and reproduce the result.

**Main risk:** everything depends on a reliable catalogue. That is why it goes first; its method is in [maneuvers.md](maneuvers.md).

## What we have and what we do not

**We have:**
- Public orbital elements of 16 Earth-observation satellites, 2013–2026, between 500 and 1,340 km. It is **low Earth orbit (LEO)**, nearly all sun-synchronous; Sentinel-6 is the exception, higher and not sun-synchronous.
- Space weather, daily and every 3 hours.
- Mission sheets and known events, with official sources.
- Time: the decline of cycle 24, the minimum of 2019–2020, and the rise and maximum of cycle 25.

**We do not have:**
- Telemetry: real propellant, anomalies on board, radiation.
- Precise orbits. Public elements carry a noise of metres to tens of metres.
- Exact mass and area. ESA DISCOS would solve part of it.

So **we only see what leaves a trace in the orbit**: drag, manoeuvres, storms and operational decisions. Nothing of what happens inside the satellite.

## State of the art

### Detecting manoeuvres
The methods and their references are in [maneuvers.md](maneuvers.md#methods-in-the-literature).

**The gap:** the methods are mature and some are validated on satellites of our fleet. What is scarce is an *open and reproducible* tool that applies them to any satellite, and an account of how a public fleet is operated today, checked against what its operators announce.

### Storms and drag
- **May 2024 (Gannon storm):** the largest in more than 20 years. The forecasts of ap failed even one day ahead. [Parker and Linares, 2024](https://arxiv.org/abs/2406.08617).
- **Starlink in that storm:** 12 satellites lost, at 300–400 km, with a *preconditioning* phase by ultraviolet radiation before the storm. [Ashraf et al.](https://arxiv.org/html/2410.16254v2)
- **February 2022:** a *minor* storm brought down 38 of 49 newly launched Starlink. [NOAA](https://www.weather.gov/news/111522-starlink).
- **Re-entries in cycle 25:** 523 Starlink, 2020–2024; the stronger the storm, the faster the decay. [Oliveira et al., 2025](https://arxiv.org/html/2505.13752v1).
- **Seen by operators, May 2024:** power use of the Sentinels' attitude control spiked, and NASA's Aura, at ~695 km, lost altitude quickly (70 m/day against 37.5 predicted **[to verify: the document could not be opened]**). [National Academies](https://www.nationalacademies.org/event/docs/D5832724565999ACC1C4DB17571C9AD314D2065709E8?noSaveAs=1).

**The gap:** recent work centres on Starlink and on orbits below 550 km. There is less on **operational Earth-observation missions between 500 and 830 km**, and on how each altitude responds across several storms.

### Cycle 25 and the cost of drag
- Densities in low orbit were 2–3 times the forecast in 2022–2026, and accumulated drag went 5–6 standard deviations beyond it. The study covers satellites **without propulsion**. [Shambaugh, 2026](https://digitalcommons.usu.edu/smallsat/2026/all2026/218).
- Capella Space designed a "low drag mode" to keep its radar satellites in orbit. [Shambaugh, 2024](https://arxiv.org/abs/2406.08342).
- How the cycle changes orbital lifetime depending on the launch year. [Lisy, MIT thesis, 2025](https://dspace.mit.edu/handle/1721.1/163035).

**The gap:** the **extra effort of keeping the orbit** (more manoeuvres, more Δv) of public missions along a cycle, measured with public data, hardly appears.

### Design against reality
- **Missions far outlive their design.** Landsat 5: 3 years by design, almost 29 in operation, thanks to an extra fuel tank ([NASA](https://science.nasa.gov/mission/landsat-5/)). Landsat 7: 5 years by design, 26 in orbit, the last ones from a lower altitude ([NASA](https://science.nasa.gov/missions/landsat-7)).
- **Cost.** The first three Sentinels were contracted for €729 million, and the B units were expected to cost 50–55 % less ([SpaceNews](https://spacenews.com/?p=10867)). Copernicus had €4.3 billion for 2014–2020 ([European Commission](https://commission.europa.eu/system/files/2020-06/db_2021_programme_statement_european_earth_observation_programme_copernicus.pdf)).

## Lines considered

| Line | Question | Decision |
|---|---|---|
| **What public data reveal** | Can the operation of a fleet be reconstructed with open data, and checked against what is announced? | **Chosen: the instrument** |
| **Storms as natural experiments** | How does each altitude respond to the large storms of 2013–2026? | **Chosen: the cause** |
| **The price of cycle 25** | How much extra effort has a stronger cycle cost each mission? | **Chosen: the consequence** |
| **Design against reality** | How much propellant does each mission use, and what life is left? | **Chosen as closing.** It needs mass and specific impulse, with large uncertainty |
| **Revisit and coverage** | How often does the fleet see a point, and how do campaigns change it? | Set aside. Feasible with SGP4; it would open the door to images |
| **Thermospheric density** | Can we measure density with our fleet? | Discarded: mature line, already done in near real time with thousands of debris objects ([Johlander et al., 2026](https://www.swsc-journal.org/10.1051/swsc/2026005)) |
| **Long-term trend by CO₂** | Does the thermosphere shrink? | Discarded: the density falls by a few percent per decade, measured over 40 years ([Saunders et al., 2011](https://eprints.soton.ac.uk/185185/1/JGR_2010JA016358.pdf)). With 13 years and 16 satellites it cannot be separated from the solar cycle. Context only |
| **Radiation** | Do the South Atlantic Anomaly and the Van Allen belts affect the fleet? | Discarded: **it leaves no trace in the orbit**. It is studied with on-board counters, as in [Sentinel-2A and 2B](https://repository.tudelft.nl/record/uuid:fda91193-77da-47b7-aa49-4695e13dadf2), or in the images, as in [Landsat](https://www.usgs.gov/core-science-systems/nli/landsat/single-event-upset) |

## The bar for publishing

Today it would not pass as a scientific paper. What is missing:

| Requirement | What it takes | Where we are |
|---|---|---|
| **Validation against ground truth** | Precision and recall against known manoeuvres, not loose examples | Reference located: the DORIS service publishes the manoeuvres of five satellites of our fleet ([maneuvers.md](maneuvers.md#ground-truth)). Not loaded yet |
| **Quantified uncertainty** | Noise and detection limit of each satellite | One first measure, with Sentinel-1B ([findings.md](findings.md)) |
| **Comparison with the state of the art** | Published methods on the same satellites, and results on the same storms | Readings pending. There is a public benchmark with three of our satellites |

**Natural path:** a preprint on arXiv or a conference, such as ESA's European Conference on Space Debris. A space weather journal would ask for more satellites, more storms and several orbital regimes.

**Decision:** publishing is not the goal from the start, but the work is done with that rigour, so the door stays open.

## Open questions
- Keep the 16 satellites or add some? TerraSAR-X and TanDEM-X, next to PAZ, or an old reference mission such as Envisat would give contrast.
- How far to go with design against reality? It needs DISCOS and assumptions on the specific impulse.
- Can the static version of the app be published with the whole history? The terms of Space-Track on derived data come first.
