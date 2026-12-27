"""Loads Space-Track into bronze, by satellite and by day: incremental and idempotent.

Bronze is the record of what Space-Track has PUBLISHED about each satellite. Every satellite is
independent: it has its own watermark (the last publication day it has loaded), so adding one to the
fleet loads only its history, and reloading one does not touch the others.

Two different granularities, on purpose:
  · What is REQUESTED and rewritten: satellite × publication day.
  · How it is STORED: one partition per satellite and month (norad=/creation_month=). One per day would
    be about 70,000 tiny files for DuckDB to open on every read. Writing merges: the days that come in
    the answer replace the ones that were there; the rest of the month is kept.

The partition keys are not named like the columns (DuckDB is case-insensitive: NORAD_CAT_ID and
norad_cat_id would clash).

A satellite's history never has holes: nothing is requested beyond its watermark without filling what
lies in between, and an empty answer for a long period stops the load.

    uv run python ingestion/load_spacetrack.py
        Incremental. Each satellite from its last loaded day (it may have been partial). A satellite
        with nothing loaded (just added to the fleet) loads its whole history, from its launch.
    uv run python ingestion/load_spacetrack.py --norad 43215 --norad 39634
        The same, only for those satellites.
    uv run python ingestion/load_spacetrack.py --since 2024-05-01 [--until 2024-05-31] [--norad ...]
        Rewrites those publication days (every satellite, or the given ones).

Output
  landing/spacetrack/<class>/run=<run>.json                              emptied when the load ends well
  bronze/spacetrack/gp_history/norad=<id>/creation_month=YYYY-MM/part.parquet
  bronze/spacetrack/satcat/snapshot_date=YYYY-MM-DD/part.parquet
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import sys
import time
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import httpx2
import pandas as pd
import spacetrack.operators as op
from dotenv import load_dotenv
from spacetrack import SpaceTrackClient

from common import BRONZE, LANDING, ROOT, LoadError, empty_landing, with_audit, with_retries, write_parquet

FLEET = ROOT / "transform" / "seeds" / "fleet.csv"
LANDING_SPACETRACK = LANDING / "spacetrack"
GP_HISTORY = BRONZE / "spacetrack" / "gp_history"
SATCAT = BRONZE / "spacetrack" / "satcat"

# Size of each request. Searching by CREATION_DATE is slow in Space-Track, so it is split:
DAYS_PER_REQUEST_GROUP = 7        # several satellites at once (the daily incremental)
DAYS_PER_REQUEST_SATELLITE = 365  # one satellite alone (its history): about 1,500 element sets a year
LONG_RANGE_DAYS = 31              # longer ranges go satellite by satellite
MIN_DAYS_WITH_DATA = 30           # one satellite with nothing published for this long is a failed answer
                                  # (the longest real gap seen is 14 days)
PAUSE_S = 3                       # Space-Track allows 30 requests per minute and 300 per hour
TIMEOUT_S = 180                   # the client's default is 30 s; a query on the history can take longer
NETWORK_ERRORS = (httpx2.TransportError,)  # timeouts and dropped connections


def read_fleet() -> list[int]:
    with open(FLEET, newline="", encoding="utf-8") as f:
        return [int(row["norad_cat_id"]) for row in csv.DictReader(f)]


def loaded_satellites() -> set[int]:
    return {int(folder.name.removeprefix("norad=")) for folder in GP_HISTORY.glob("norad=*")}


def last_loaded_day(norad: int) -> date | None:
    """Each satellite's watermark is its own data: the last day of its most recent month."""
    months = sorted((GP_HISTORY / f"norad={norad}").glob("creation_month=*/part.parquet"))
    if not months:
        return None
    days = pd.read_parquet(months[-1], columns=["CREATION_DATE"])["CREATION_DATE"].str[:10]
    return date.fromisoformat(days.max())


def save_landing(kind: str, run: str, records: list[dict]) -> None:
    """Leaves the answer as it came. If the run fails, this is what there is to investigate."""
    folder = LANDING_SPACETRACK / kind
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f"run={run}.json").write_text(json.dumps(records), encoding="utf-8")


def merge_partition(target: Path, new: pd.DataFrame) -> None:
    """The days in the answer replace the ones that were there; the other days of the month stay.
    A day that is not in the answer is not touched: an empty answer never deletes data."""
    if target.exists():
        old = pd.read_parquet(target)
        new_days = set(new["CREATION_DATE"].str[:10])
        old = old[~old["CREATION_DATE"].str[:10].isin(new_days)]
        new = pd.concat([old, new], ignore_index=True)
    write_parquet(new.sort_values(["CREATION_DATE", "GP_ID"], ignore_index=True), target)


def load_satcat(st: SpaceTrackClient, norads: list[int], now: datetime, run: str) -> dict[int, date]:
    """Daily snapshot of the catalogue. Returns each satellite's launch date: where its history starts."""
    records = with_retries(
        lambda: st.satcat(norad_cat_id=norads, current="Y", timeout=TIMEOUT_S), "satcat", NETWORK_ERRORS
    )
    save_landing("satcat", run, records)

    # An incomplete snapshot would replace today's good one, and silver would not notice who is missing.
    missing = set(norads) - {int(r["NORAD_CAT_ID"]) for r in records}
    if missing:
        raise LoadError(f"satcat: {sorted(missing)} not in the answer; the snapshot is not written")

    df = with_audit(pd.DataFrame(records), "space-track", f"satcat norad_cat_id={len(norads)} ids", now)
    write_parquet(df, SATCAT / f"snapshot_date={now.date()}" / "part.parquet")
    print(f"satcat: {len(records)} satellites")
    return {int(r["NORAD_CAT_ID"]): date.fromisoformat(r["LAUNCH"]) for r in records if r.get("LAUNCH")}


def start_day(norad: int, launch: date | None, since: date | None) -> date:
    """First day to request. Never later than the watermark (or than the launch, if nothing is loaded):
    starting later would leave a hole that no incremental load would ever fill."""
    complete_until = last_loaded_day(norad) or launch
    if complete_until is None:
        raise LoadError(f"{norad}: nothing loaded and no launch date in the catalogue; unknown start of its history")
    if since is None:
        return complete_until
    if since > complete_until:
        print(f"  {norad}: only complete until {complete_until}; starting there instead of {since}")
        return complete_until
    return max(since, launch) if launch else since  # nothing is published before the launch


def plan(norads: list[int], launches: dict[int, date], since: date | None) -> dict[date, list[int]]:
    """Which day each satellite starts from. The ones that share it are requested together."""
    groups: dict[date, list[int]] = defaultdict(list)
    for norad in norads:
        groups[start_day(norad, launches.get(norad), since)].append(norad)
    return dict(sorted(groups.items()))


def load_gp_history(st: SpaceTrackClient, norads: list[int], since: date, until: date, now: datetime, run: str) -> None:
    days_per_request = DAYS_PER_REQUEST_SATELLITE if len(norads) == 1 else DAYS_PER_REQUEST_GROUP
    start = since
    while start <= until:
        end = min(start + timedelta(days=days_per_request - 1), until)
        # Up to the day after, to include the whole of `end`
        creation_date = op.inclusive_range(start, end + timedelta(days=1))
        records = with_retries(
            lambda: st.gp_history(
                norad_cat_id=norads, creation_date=creation_date, orderby="creation_date asc", timeout=TIMEOUT_S
            ),
            f"gp_history {start}..{end}",
            NETWORK_ERRORS,
        )
        save_landing("gp_history", f"{run}_{start}_{end}_{norads[0]}", records)

        df = pd.DataFrame(records)
        if not df.empty:
            # The range is inclusive: drop rows published at exactly 00:00:00 of the following day
            df = df[df["CREATION_DATE"].str[:10] <= end.isoformat()]

        # The next chunk would move the watermark past this one, and it would never be requested again.
        if df.empty and len(norads) == 1 and (end - start).days + 1 >= MIN_DAYS_WITH_DATA:
            raise LoadError(f"{norads[0]}: empty answer for {start}..{end}; run again to continue from there")

        if not df.empty:
            request = f"gp_history norad_cat_id={','.join(map(str, norads))} creation_date={start}..{end}"
            df = with_audit(df, "space-track", request, now)
            keys = [df["NORAD_CAT_ID"].astype(int), df["CREATION_DATE"].str[:7]]
            for (norad, month), rows in df.groupby(keys):
                merge_partition(GP_HISTORY / f"norad={norad}" / f"creation_month={month}" / "part.parquet", rows)
        print(f"  {start}..{end}  {len(df):>6} element sets  ({len(norads)} satellites)", flush=True)
        start = end + timedelta(days=1)
        time.sleep(PAUSE_S)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--norad", type=int, action="append", help="only this satellite (repeatable); default: the fleet")
    parser.add_argument("--since", type=date.fromisoformat, help="rewrite from this publication day (YYYY-MM-DD)")
    parser.add_argument("--until", type=date.fromisoformat, help="up to and including this day (default: today)")
    args = parser.parse_args()

    load_dotenv(ROOT / ".env")
    user, password = os.environ.get("SPACETRACK_USER"), os.environ.get("SPACETRACK_PASSWORD")
    if not user or not password:
        raise LoadError("SPACETRACK_USER and SPACETRACK_PASSWORD are not set (.env at the repository root)")

    now = datetime.now(timezone.utc)
    run = now.strftime("%Y%m%dT%H%M%SZ")
    until = args.until or now.date()
    fleet = read_fleet()
    norads = args.norad or fleet
    outside = set(norads) - set(fleet)
    if outside:
        print(f"Warning: {sorted(outside)} not in fleet.csv: they reach silver, but gold only has the fleet")

    with SpaceTrackClient(identity=user, password=password) as st:
        # Always every satellite in bronze: a partial snapshot would replace the one of the day
        launches = load_satcat(st, sorted(set(fleet) | set(norads) | loaded_satellites()), now, run)
        groups = plan(norads, launches, args.since)
        print(f"Plan ({'rewrite' if args.since else 'incremental'}) until {until}:")
        for start, group in groups.items():
            print(f"  from {start}: {group}")
        for start, group in groups.items():
            # Long ranges (history, wide rewrites) go satellite by satellite, in one-year chunks
            batches = [[norad] for norad in group] if (until - start).days > LONG_RANGE_DAYS else [group]
            for batch in batches:
                load_gp_history(st, batch, start, until, now, run)

    empty_landing(LANDING_SPACETRACK)
    print("Done.")


if __name__ == "__main__":
    try:
        main()
    except LoadError as error:
        sys.exit(f"ERROR: {error}")
