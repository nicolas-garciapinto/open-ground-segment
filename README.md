# Orbit-to-Pixel

**When does an Earth-observation satellite pass over a place, which images did it actually take, and how many are usable?**

Orbit-to-Pixel is an open satellite-data pipeline built on a modern data stack. It joins two public sources:

- **Orbits:** daily snapshots of orbital elements (CCSDS OMM) from CelesTrak, propagated with SGP4 to predict passes over an area of interest.
- **Images:** the Copernicus Data Space Ecosystem STAC catalogue, with real Sentinel-2 acquisitions and their cloud cover.

and compares predicted passes with real acquisitions to measure revisit time and usable-image rate.

## Status

🚧 Phase 0: environment and first look at the data.

## Stack

Python (uv) · Skyfield / SGP4 · DuckDB · dbt · Streamlit · GitHub Actions

## Run it

```bash
uv sync
uv run python scripts/primer_vistazo.py
```

## Author

Nicolás García Pinto — data & solutions architect with a physics background.
