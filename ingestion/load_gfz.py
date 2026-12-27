"""Loads space weather from GFZ Potsdam (Kp, ap, Ap, SN, F10.7 since 1932) into bronze.

The source is a single text file that GFZ regenerates every day and corrects backwards (Kp and ap
stay provisional for about two months, sunspots for about six). We do not keep those corrections as
history, the source does. That is why bronze is ONE table, overwritten in full on every load.
The source also has a 30-day file (nowcast), but it adds nothing over this one.

The risk of overwriting everything is that a bad download (truncated, an error page) wipes the good
table. The file is validated first; if anything looks wrong, the load stops and bronze is not touched.

    uv run python ingestion/load_gfz.py                 # download and load
    uv run python ingestion/load_gfz.py --file <path>   # load a local file (tests, reprocessing)
"""

from __future__ import annotations

import argparse
import sys
from datetime import date, datetime, timezone
from http.client import HTTPException
from pathlib import Path
from urllib.request import urlopen

import pandas as pd
import truststore

from common import BRONZE, LANDING, LoadError, empty_landing, with_audit, with_retries, write_parquet

truststore.inject_into_ssl()  # validate certificates with the system store (Windows), not Python's bundle

LANDING_GFZ = LANDING / "gfz"
BRONZE_FILE = BRONZE / "gfz" / "kp_ap_f107" / "data.parquet"

URL = "https://kp.gfz.de/fileadmin/files_for_gfz_cms/Kp_ap_Ap_SN_F107_since_1932.txt"
TIMEOUT_S = 120
NETWORK_ERRORS = (OSError, HTTPException)  # connection, timeout, HTTP status and truncated answers

# Format: https://kp.gfz.de/app/format/Kp_ap_Ap_SN_F107_format.txt
# 28 numeric fields separated by spaces; -1 = missing. Stored as text, not interpreted.
COLUMNS = (
    ["YYY", "MM", "DD", "DAYS", "DAYS_M", "BSR", "DB"]
    + [f"KP{i}" for i in range(1, 9)]
    + [f"AP{i}" for i in range(1, 9)]
    + ["AP_DAILY", "SN", "F107OBS", "F107ADJ", "D"]
)

FIRST_DAY = date(1932, 1, 1)
MAX_STALENESS_DAYS = 5  # if the last day of the file is older than this, the source is not being updated


def fetch() -> bytes:
    with urlopen(URL, timeout=TIMEOUT_S) as response:
        return response.read()


def download(run: str) -> Path:
    content = with_retries(fetch, "gfz", NETWORK_ERRORS)
    LANDING_GFZ.mkdir(parents=True, exist_ok=True)
    target = LANDING_GFZ / f"run={run}.txt"
    target.write_bytes(content)
    print(f"downloaded {len(content) / 1e6:.2f} MB to {target}")
    return target


def parse(path: Path) -> pd.DataFrame:
    rows = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip() or line.startswith("#"):
            continue
        fields = line.split()
        if len(fields) != len(COLUMNS):
            raise LoadError(f"line {n}: {len(fields)} fields, expected {len(COLUMNS)}")
        rows.append(fields)
    if not rows:
        raise LoadError("the file has no data rows")
    return pd.DataFrame(rows, columns=COLUMNS)


def validate(df: pd.DataFrame, today: date) -> None:
    """Stops the load unless the file looks like the complete, up-to-date history."""
    try:
        days = pd.to_datetime(df["YYY"] + "-" + df["MM"] + "-" + df["DD"], format="%Y-%m-%d").dt.date
    except ValueError as error:
        raise LoadError(f"unreadable dates: {error}") from error
    problems = []

    if days.iloc[0] != FIRST_DAY:
        problems.append(f"starts on {days.iloc[0]}, not {FIRST_DAY}: incomplete file")
    if not days.is_unique:
        problems.append("repeated days")
    expected = (days.iloc[-1] - days.iloc[0]).days + 1
    if len(df) != expected:
        problems.append(f"{len(df)} days, but the range spans {expected}: missing days")
    staleness = (today - days.iloc[-1]).days
    if staleness > MAX_STALENESS_DAYS:
        problems.append(f"the last day is {days.iloc[-1]} ({staleness} days ago): the source is not being updated")

    # The safety net of overwriting: never load less than what is already there.
    if BRONZE_FILE.exists():
        previous = len(pd.read_parquet(BRONZE_FILE, columns=["YYY"]))
        if len(df) < previous:
            problems.append(f"{len(df)} rows against {previous} in bronze: the file has shrunk")

    if problems:
        raise LoadError("validation failed, bronze is not touched:\n  - " + "\n  - ".join(problems))
    print(f"validated: {len(df):,} days, {days.iloc[0]}..{days.iloc[-1]}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--file", type=Path, help="local file instead of downloading")
    args = parser.parse_args()

    now = datetime.now(timezone.utc)
    source = args.file or download(now.strftime("%Y%m%dT%H%M%SZ"))
    df = parse(source)
    validate(df, now.date())
    write_parquet(with_audit(df, "gfz", str(args.file or URL), now), BRONZE_FILE)
    print(f"bronze overwritten to {BRONZE_FILE}")

    if not args.file:
        empty_landing(LANDING_GFZ)
    print("Done.")


if __name__ == "__main__":
    try:
        main()
    except LoadError as error:
        sys.exit(f"ERROR: {error}")
