"""Runs the platform end to end: every ingestion, the source freshness check, then dbt build.

    uv run python pipeline.py                  # everything
    uv run python pipeline.py --only-dbt       # transform only
    uv run python pipeline.py --skip-dbt       # ingest only
    uv run python pipeline.py --select fleet_monitoring   # passed to dbt
    uv run python pipeline.py --since 2026-10-01          # rewrite Space-Track from a date

Fail-fast: if an ingestion fails or a source is too old, dbt build does not run
(the landing zone is kept for inspection, as each loader already does). Freshness
is only checked after ingesting: --only-dbt builds whatever is there. The exit code
is non-zero on any failure, so this can be scheduled later without changes.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
TRANSFORM = ROOT / "transform"
# Where bronze and the warehouse live. Every step gets it as an absolute path, so the staging views
# built by dbt can be read from any folder.
DATA = Path(os.environ.get("OGS_DATA_DIR") or ROOT / "data").resolve()

# Ingestions in run order. New sources are added here and nowhere else.
INGESTIONS: dict[str, list[str]] = {
    "gfz": ["ingestion/load_gfz.py"],
    "spacetrack": ["ingestion/load_spacetrack.py"],
}


def run_step(name: str, cmd: list[str], cwd: Path) -> None:
    print(f"\n=== {name} ===", flush=True)
    started = time.perf_counter()
    result = subprocess.run(cmd, cwd=cwd, env={**os.environ, "OGS_DATA_DIR": DATA.as_posix()})
    elapsed = time.perf_counter() - started
    if result.returncode != 0:
        print(f"=== {name}: FAILED (exit {result.returncode}) after {elapsed:.0f}s ===")
        sys.exit(result.returncode)
    print(f"=== {name}: ok in {elapsed:.0f}s ===", flush=True)


def dbt_executable() -> str:
    # The dbt installed next to the running interpreter (the uv venv), not a global one.
    found = shutil.which("dbt", path=str(Path(sys.executable).parent))
    if not found:
        sys.exit("dbt not found in this environment; run through `uv run`.")
    return found


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--only-dbt", action="store_true", help="skip ingestion")
    mode.add_argument("--skip-dbt", action="store_true", help="ingest only")
    parser.add_argument("--select", help="dbt selector, passed to dbt build")
    parser.add_argument("--since", help="YYYY-MM-DD, passed to the Space-Track loader")
    args = parser.parse_args()

    started = time.perf_counter()

    if not args.only_dbt:
        for name, script in INGESTIONS.items():
            cmd = [sys.executable, *script]
            if name == "spacetrack" and args.since:
                cmd += ["--since", args.since]
            run_step(f"ingest · {name}", cmd, ROOT)

    if not args.only_dbt and not args.skip_dbt:
        # dbt build does not check freshness. Warnings are printed; errors stop the pipeline.
        run_step("source freshness", [dbt_executable(), "source", "freshness", "--profiles-dir", "."], TRANSFORM)

    if not args.skip_dbt:
        # cwd = transform/: that is where the dbt project and profiles.yml are
        cmd = [dbt_executable(), "build", "--profiles-dir", "."]
        if args.select:
            cmd += ["--select", args.select]
        run_step("dbt build", cmd, TRANSFORM)

    print(f"\nPipeline finished in {time.perf_counter() - started:.0f}s")


if __name__ == "__main__":
    main()
