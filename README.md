# open-ground-segment

A small, open **ground segment** for a fleet of satellites, built on public data.

In the space industry, the ground segment is everything on Earth that keeps satellites working: flight dynamics, monitoring, data processing. This repository is a data-architecture take on it: a local warehouse that ingests public orbital data and space weather, models them into reusable facts and dimensions, and serves them to a web app.

You choose the fleet: it is one CSV file, with satellites in any kind of orbit. The one that comes with the repository has 16 Earth-observation satellites in low Earth orbit (Copernicus Sentinels, Landsat 8 and 9, PAZ), with their whole history since launch.

Everything runs locally: Python for ingestion, Parquet for storage, DuckDB as the engine, dbt for modelling and tests, FastAPI to serve, TypeScript for the app.

---

## Architecture

```
Space-Track ─┐
             ├─► landing ─────► bronze ──────► staging ───► silver ────► gold ─────────► API ──────► web app
GFZ Potsdam ─┘   raw answers    as published   typed and    entities     dimensional     read-only   3D globe,
                 of the run     (Parquet)      renamed                   model                       SGP4 in browser
```

| Layer | What lives there | Stored as |
|---|---|---|
| **landing** | Raw answers of the current run | Files, deleted after a successful load |
| **bronze** | What the source published, as received (all text), plus audit columns | Parquet. Space-Track by satellite and month of publication; GFZ, one file |
| **staging** | One model per source table: types and names, no logic | dbt views |
| **silver** | Entities: `satellite`, `orbital_elements`, `space_weather_daily`, `geomagnetic_activity` | dbt tables |
| **gold_core** | Dimensional model shared by every use case, and the semantic layer | dbt tables and views |
| **gold_<use case>** | What a use case needs on top. For now, `gold_fleet_monitoring.fleet_status` | dbt views |

### The dimensional model

| Fact | Grain | `dim_date` | `dim_satellite` | `dim_mission` |
|---|---|---|---|---|
| `fct_orbit_observation` | Satellite × observation, latest published version | epoch and publication | ✔ | through the satellite |
| `fct_space_weather_daily` | UTC day | ✔ | | |
| `fct_geomagnetic_activity` | 3-hour UTC interval | ✔ | | |

`gold_core.semantic_column` holds the definition and unit of every column, and `gold_core.semantic_relationship`, the joins between tables.

---

## Running it

Requires [uv](https://docs.astral.sh/uv/) and a free [Space-Track](https://www.space-track.org) account.

```bash
# credentials, in a .env file at the root (not versioned)
SPACETRACK_USER=...
SPACETRACK_PASSWORD=...

uv sync
uv run python pipeline.py                # everything: ingest, check freshness, dbt build
uv run python pipeline.py --only-dbt     # transform only
```

The first run loads the whole history of the fleet, one satellite and one year at a time. After that, each run only asks for what is new.

Web app (Node 20+), in two terminals:

```bash
uv run uvicorn api.main:app --reload --port 8000     # API, from the repository root
cd app && npm install && npm run dev                 # app on http://localhost:5173
```

### Try it without a Space-Track account

`make_synthetic_bronze.py` invents a few weeks of data for the whole fleet, with the format of the real sources, in `data_synthetic/`. Your real data in `data/` is not touched. **The numbers are made up**, launch dates included: they show how the platform works, not how the satellites are.

```bash
uv sync
uv run python scripts/make_synthetic_bronze.py
export OGS_DATA_DIR=data_synthetic                       # this terminal now works on the invented data
uv run python pipeline.py --only-dbt
uv run pytest                                            # API and validation script
uv run uvicorn api.main:app --port 8000                  # and the web app, as above
unset OGS_DATA_DIR                                       # back to data/
```

In PowerShell, the variable is set and removed like this:

```powershell
$env:OGS_DATA_DIR = "data_synthetic"
Remove-Item Env:OGS_DATA_DIR
```

Dates are relative to today: generate the data again if you build another day. GitHub Actions does the same on every push (`.github/workflows/ci.yml`).

### Choosing your fleet

1. Edit `transform/seeds/fleet.csv`: one row per satellite, with its NORAD catalogue number, the name you want to see, its mission and optional notes.
2. Every mission in that file needs a row in `transform/seeds/missions.csv`.
3. Run `pipeline.py`. A satellite that is new loads its whole history, from its launch.

`known_events.csv` and `scripts/validate_history.sql` describe the fleet of this repository. Events can only refer to satellites of the fleet: replace those rows with yours, or leave only the header.

### Step by step

```bash
uv run python ingestion/load_gfz.py                                    # space weather
uv run python ingestion/load_spacetrack.py                             # incremental
uv run python ingestion/load_spacetrack.py --norad 43215               # only one satellite
uv run python ingestion/load_spacetrack.py --since 2026-09-01          # rewrite from a publication date

cd transform
uv run dbt build                                                       # seeds, models and tests
uv run dbt docs generate && uv run dbt docs serve                      # lineage graph
```

Data goes to `data/`. To keep it somewhere else, set the environment variable `OGS_DATA_DIR` (an absolute path, if you run dbt by hand): ingestion, dbt and the API all read it.

To explore the warehouse: `duckdb -ui data/warehouse.duckdb`. Close it before building, because DuckDB allows a single writing process. The staging views read bronze directly; if the warehouse was built with `dbt build` instead of `pipeline.py`, they only resolve from `transform/`.

After a large load, `scripts/validate_history.sql` reviews the whole history, with the expected result of each check:

```bash
duckdb -readonly data/warehouse.duckdb -f scripts/validate_history.sql
```

---

## Design principles

New sources and models follow the same rules.

### Ingestion
- **Landing is a loading zone, not an archive.** It is emptied after a successful run, and kept when a run fails, to investigate.
- **Bronze is what the source published.** Space-Track is stored by satellite and month of publication, not by the date the data describes, so a late correction lands when it was published and is never lost. GFZ corrects its file backwards and keeps its own history, so bronze keeps one copy that is overwritten in full.
- **Idempotent.** What is requested replaces what was there for those days. Running it twice gives the same result.
- **Incremental, with the watermark derived from the data.** Each satellite continues from its own last loaded day: there is no state file to get out of sync.
- **No silent holes.** Nothing is requested beyond the watermark without filling what lies in between, and an empty answer where there should be data stops the load.
- **Validate before overwriting.** An incomplete catalogue or a truncated file never replaces a good one. Files are written aside and swapped in one step.
- **Polite to the source.** Small requests, its rate limits respected, retries with a pause.

### Modelling
- **Stable keys over names.** Satellites are identified by NORAD catalogue number. Names are attributes: they are not uniform and they change (one satellite was published under another mission's name in its first days).
- **Bitemporal.** Every element set carries the instant it describes (`epoch_utc`) and when it was published (`published_at_utc`), and every version is kept.
- **Silver holds entities, not reports.** What exists in the source plus deterministic physical derivations, for every satellite in bronze. Window functions and thresholds belong to gold, except to resolve the identity of the entity (grouping the republications of one observation).
- **The fleet is a choice, so it lives in gold.** `fleet.csv` says what to download and which satellites reach `dim_satellite`.
- **Derive from the primary measurement.** Size, altitude and period come from the mean motion, published with 8 decimals, not from the rounded values the source also publishes.
- **Gold measures, it does not judge.** It holds well-defined measurements, with units. What counts as an event is decided later, on top.
- **No assumption about the orbit.** Models and tests must work for low, geostationary, equatorial or highly elliptical orbits.
- **Simple over complete.** A model or a column exists because something needs it. No incremental models: rebuilding everything takes seconds, and a late publication can change observations already computed.
- **Explicit output.** Every model lists its columns in its final `select`. `select *` is fine in the CTEs before it.
- **Semantics defined once.** Each measure is defined in one place (`transform/models/_definitions*.md`), with its method and caveats. dbt writes definitions, units and joins into the warehouse, so they travel with the data. Column names carry the unit (`_km`, `_m`, `_cm_s`, `_hours`).
- **History is rebuildable.** Deleting the warehouse and building again gives the same result from bronze.

### Serving
- **Consumers read gold through an API, never the file.** The web app is the first one; an agent or an MCP server would use the same contract.
- **Short-lived read-only connections.** One per request, so dbt can write in between. While it writes, the API answers 503 instead of hanging.
- **Propagate where you display.** The API serves element sets in the standard OMM format and the browser propagates them with SGP4, the model they were fitted with.
- **Thresholds belong to the viewer.** What is fresh, or how large a jump has to be to stand out, is a setting of the app.

### Quality
- **Contracts with the source:** constants of the header, units (the semi-major axis recomputed with Kepler's third law matches the published one to within 1 m) and columns in their place.
- **Completeness:** every satellite of the fleet is in the last catalogue snapshot and has recent element sets, and space weather has no missing days or intervals. A late start or an empty month only warn, because the source can cause them.
- **Documentation:** a column without a definition, or a measure without a unit, fails the build.
- **Continuous integration:** every push builds and tests everything on synthetic data, with no secrets.
- **Freshness:** `pipeline.py` stops before building if a source is more than 5 days old.

---

## Repository layout

```
pipeline.py             runs everything end to end
ingestion/              one loader per source, and what they share (common.py)
transform/              dbt project
  seeds/                the fleet, its missions and its known events
  models/               staging, silver and gold, with their definitions
  macros/               schema names, a generic test and the semantic layer
  tests/                contracts and completeness checks
api/                    read-only API (FastAPI)
app/                    web app (Vite + TypeScript, globe.gl, satellite.js)
scripts/                synthetic data, and validation of the loaded history
tests/                  the API and the validation script, on whatever warehouse is built
research/               direction, mission sheets, manoeuvres and findings
data/                   local only, not versioned
```

---

## Research

- [Research direction](research/research-direction.md): the thesis, the state of the art, and what is missing to publish it.
- [Mission sheets](research/missions.md): what each mission is designed to do, with sources.
- [Manoeuvres](research/maneuvers.md): what trace each kind leaves in public elements, how others detect them, and the draft specification of the catalogue.
- [Findings](research/findings.md): what the data has shown so far, with its evidence.

---

## Roadmap

**Next: the analysis**
- [ ] Changes of eccentricity, inclination and node between observations
- [ ] Noise and stable baseline of each satellite, to flag when it drifts away from its own altitude or inclination, with no fixed ranges per orbit type
- [ ] Manoeuvre catalogue, calibrated on the history and validated against published manoeuvres
- [ ] Drag against space weather and the solar cycle

**Platform**
- [ ] Ingestion: stop asking for a satellite after its re-entry date (today, loading one that re-entered more than a year ago stops with an error)
- [ ] Ingestion: compare the number of loaded publications with the one Space-Track declares
- [ ] Recent elements test: a satellite the source loses for a few days should warn, not stop the build
- [ ] Types of the app generated from the API

**More sources**
- [ ] Physical properties of satellites (ESA DISCOS), conjunction messages and re-entries (Space-Track), image catalogues (Copernicus), manoeuvre logs (International DORIS Service)

**Vision, with no dates**

That anyone can download the platform, choose the satellites they want to study and reproduce the analysis at home.

- **A core that does not depend on the orbit, plus analysis modules by regime.** Ingestion, silver, the API, the app and the manoeuvre catalogue are common. Drag and storms belong to low orbit, the first module; very low orbit, medium orbit and geostationary would come later, each with its own forces.
- **Any satellite up to silver**, whether or not it is in the fleet, with volumes such as a constellation of thousands.
- **Choosing satellites from the app**, instead of editing `fleet.csv`.
- **Easy to install for others:** one command, and a guide to study your own satellites.
- **A documented and validated manoeuvre method** that others can reuse.
- **A public static version** with the history loaded, once the terms of Space-Track have been reviewed.

---

## Data sources and licence

The code is under the [MIT licence](LICENSE). It does not cover the data, which is not included: each user downloads it with their own account.

- **Orbital elements and satellite catalogue:** [Space-Track.org](https://www.space-track.org), under its user agreement. Transferring its data needs prior approval; its [documentation](https://www.space-track.org/documentation) gives a general one for basic data (element sets, catalogue, re-entries) if the source is cited. Read the current terms before publishing data.
- **Kp, ap and F10.7:** GFZ Potsdam, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Matzka, J., Stolle, C., Yamazaki, Y., Bronkalla, O. and Morschhauser, A. (2021), *The geomagnetic Kp index and derived indices of geomagnetic activity*, Space Weather, [doi:10.1029/2020SW002641](https://doi.org/10.1029/2020SW002641). F10.7 is provided by the Dominion Radio Astrophysical Observatory and Natural Resources Canada: Tapping, K. F. (2013), [doi:10.1002/swe.20064](https://doi.org/10.1002/swe.20064).
- **Sunspot number:** WDC-SILSO, Royal Observatory of Belgium, CC BY-NC 4.0. It comes in the GFZ file and stays in bronze and staging.
- **Globe textures:** NASA Blue Marble, from the `three-globe` package.

---

*Developed with AI assistance.*
