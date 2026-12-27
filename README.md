# open-ground-segment

A small, open **ground segment** for a fleet of Earth-observation satellites, built on public data.

In the space industry, the ground segment is everything on Earth that keeps satellites working: flight dynamics, monitoring, data processing. This repository is a data-architecture take on it: a local warehouse that ingests public orbital data for a fleet of 16 satellites (Copernicus Sentinels, Landsat 8/9, PAZ), models it into reusable entities, and supports use cases built on top of it, starting with **fleet monitoring**.

Everything runs locally: Python for ingestion, Parquet for storage, DuckDB as the engine, dbt for modelling and tests.

> Status: ingestion and silver layer working for Space-Track. Gold layer and dashboard in progress.

---

## Architecture

```
Space-Track API ──► landing (transient) ──► bronze (Parquet) ──► staging ──► silver ──► gold ──► API ──► web app
                     raw JSON per run        publication log      typed       entities    use cases  read-only  3D globe,
                     deleted on success      partitioned by day   & renamed   (reusable)             serving    SGP4 in browser
```

| Layer | What lives there | Materialization |
|---|---|---|
| **landing** | Raw API responses of the current run | Files, deleted after a successful load |
| **bronze** | What the source published, as received (all text) + audit columns | Parquet, hive-partitioned |
| **staging** | One model per source table: types and names, no logic | dbt views |
| **silver** | Reusable entities: `satellite`, `orbital_elements` | dbt tables |
| **gold/core** | Dimensional model shared by all use cases: facts (`fct_orbit_observation`, `fct_space_weather_daily`, `fct_geomagnetic_activity`) and dimensions (`dim_satellite`, `dim_mission`, `dim_date`) | dbt tables and views |
| **gold/<use case>** | Use-case models (fleet monitoring first) | dbt views |

---

## Design principles

These are the decisions the project is built on. New sources follow the same patterns.

### Ingestion
- **Landing is a loading zone, not an archive.** The source keeps the history, and bronze keeps the data as received. Landing is emptied after a successful run and kept only when a run fails, for debugging.
- **Bronze is partitioned by publication day, not by event time.** Each partition holds what the source published that day. A closed day never changes, so late corrections of old records land in the day they were published and are never lost.
- **Idempotent insert-overwrite.** Each run rewrites whole partitions for the days it fetches. Running it twice gives the same result, and bronze never holds duplicates.
- **Incremental by default, with the watermark derived from the data.** The latest existing partition is the watermark: there is no state file to get out of sync. The last day is always re-fetched, because it may have been partial. Backfill is the same code with an explicit start date.
- **Atomic writes.** Partitions are written to a temporary file and swapped in one step, so a crash never leaves a half-written partition.
- **Polite to the source.** Small requests, the source's rate limits respected, timeouts and retries with backoff.

### Modelling
- **Stable keys over names.** Satellites are identified by NORAD catalogue number. Names are attributes: they are inconsistent across the catalogue and change over time (one satellite was published under another mission's name during its first days).
- **Bitemporal by design.** Every orbital element set carries *valid time* (`epoch_utc`, the instant it describes) and *transaction time* (`published_at_utc`, when it was published). All versions are kept. Analyses can use everything known today, and alerts can be replayed with only what was known at that moment.
- **Silver holds entities, not reports.** Silver keeps what exists in the source plus deterministic physical derivations (altitude, period). Anything that depends on a question (an area of interest, a time window, a threshold) belongs to gold, except to resolve the identity of the entity (grouping republications of the same observation).
- **History is rebuildable.** `satellite` is a type-2 slowly changing dimension built from daily catalogue snapshots in bronze, not from stateful snapshots. Dropping the database and rebuilding reproduces the same history.
- **One source of truth for the fleet.** `transform/seeds/fleet.csv` is both the ingestion parameter and the dbt seed. Silver keeps every satellite in bronze; only the fleet reaches gold.
- **Derive from the primary measurement.** Physical quantities are computed from what the source actually measured (mean motion, 8 decimals), not from the derived values it publishes, which can be rounded (the published semi-major axis is rounded to the metre: too coarse to see drag).
- **Gold measures, it does not judge.** Use-case models hold well-defined measurements (changes between consecutive element sets, with units). What counts as an event is decided later, on top, once it has been observed and validated.
- **Reusable without over-building.** A model or column exists because a use case needs it. Precomputed windows and aggregates stay out unless several use cases share them; reusable bases live in `gold/core`.
- **Semantics defined once.** Every measure is defined in one place (`transform/models/_definitions.md`) with its unit, method and caveats. dbt writes the definitions into the warehouse as column comments and, with units and declared joins, as two tables (`gold_core.semantic_column`, `gold_core.semantic_relationship`), so they travel with the data to the dashboard and to any other consumer. Column names carry the unit (`_km`, `_m`, `_cm_s`, `_hours`).

### Serving
- **Consumers read gold through an API, never the file.** A small read-only API is the serving layer: the web app is its first consumer, and an agent or an MCP server would use the same contract. It also serves the semantic layer, so every screen can show what each measure means.
- **Short-lived read-only connections.** DuckDB allows a single writer, so the API opens a read-only connection per request and returns 503 while dbt is writing, instead of hanging or blocking the pipeline.
- **Propagate where you display.** The API serves element sets in the standard OMM format; the browser propagates them with SGP4 (the model they were fitted with), so positions move live without precomputing anything.
- **A component library, not a one-off page.** The web app is built from small documented modules: data client, orbital mechanics, and visual components that know nothing about where their data comes from.

### Quality
- **Contract tests** check that the source still means what we think: header constants (`EARTH`, `TEME`, `UTC`, `SGP4`), units (the semi-major axis recomputed from mean motion with Kepler's third law matches the published one to within 1 m; perigee and apogee, to within 100 m). They assume nothing about the orbit: the fleet can hold satellites in low, geostationary, equatorial or highly elliptical orbits.
- **Completeness tests** catch silent failures: every fleet satellite has a current catalogue entry and recent element sets.
- **Freshness checks** on the sources, run by `pipeline.py` between ingestion and `dbt build`.

---

## Repository layout

```
ingestion/              one loader per source (load_spacetrack.py)
transform/              dbt project
  seeds/fleet.csv       the monitored fleet
  models/staging/       one folder per source
  models/silver/        reusable entities
  tests/                custom data tests
api/                    read-only serving API (FastAPI)
app/                    web app (Vite + TypeScript, globe.gl, satellite.js)
  src/api/              the only module that talks to the API
  src/orbit/            orbital mechanics in the browser (SGP4)
  src/components/       reusable visual components (globe, time series, mission list, tables, definitions)
  src/views/            screens that compose components: fleet, satellite
  src/state/            shared data and viewer settings (thresholds, time range)
  src/lib/              small helpers: time, formats, statistics
notebooks/              exploration
data/                   local only, not versioned (landing, bronze, warehouse.duckdb)
```

---

## Running it

Requires [uv](https://docs.astral.sh/uv/) and a free [Space-Track](https://www.space-track.org) account.

```bash
# credentials in .env (not versioned)
SPACETRACK_USER=...
SPACETRACK_PASSWORD=...

uv sync
uv run python pipeline.py                                       # everything: ingest, then dbt build
```

Or step by step:

```bash
uv run python ingestion/load_gfz.py                             # space weather
uv run python ingestion/load_spacetrack.py                      # incremental (a new satellite loads its whole history)
uv run python ingestion/load_spacetrack.py --since 2026-09-01   # rewrite from a publication date

cd transform
uv run dbt build                                            # seeds, models and tests
uv run dbt source freshness
uv run dbt docs generate && uv run dbt docs serve           # lineage graph
```

Data goes to `data/`. To keep it somewhere else, set the environment variable `OGS_DATA_DIR` to an absolute path: ingestion, dbt and the API all read it.

Explore the warehouse with the DuckDB UI: `duckdb -ui data/warehouse.duckdb`. The staging views read bronze directly; if the warehouse was built with `dbt build` instead of `pipeline.py`, they only resolve from `transform/`.

Web app (Node 20+), in two terminals:

```bash
uv run uvicorn api.main:app --reload --port 8000     # API, from the repository root
cd app && npm install && npm run dev                 # app on http://localhost:5173
```

---

## Roadmap

- [x] Space-Track ingestion (orbital element history and catalogue)
- [x] Silver entities with versioning and tests
- [ ] Fleet monitoring: manoeuvre detection, publication health
- [x] Serving API and 3D globe with live positions and ground tracks
- [x] Fleet monitoring v1: fleet health and satellite views, thresholds as viewer settings, definitions on screen
- [ ] Stability checks per satellite: learn each one's own stable baseline (altitude, inclination) and flag when it drifts away from it, with no fixed ranges per orbit type
- [ ] Mission comparisons, ground-track swath, daily data health
- [ ] More sources: conjunction messages and re-entries (Space-Track), image catalogues (Copernicus)

---

*Developed with AI assistance.*
