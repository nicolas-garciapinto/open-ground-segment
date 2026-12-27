"""What both loaders share: where the data lives, retries, audit columns and atomic writes.

Every loader follows the same steps: download to landing, validate, write bronze, empty landing.
If something fails, bronze keeps what it had and landing keeps what was received.
"""

from __future__ import annotations

import os
import shutil
import time
from collections.abc import Callable
from datetime import datetime
from pathlib import Path
from typing import TypeVar

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DATA = Path(os.environ.get("OGS_DATA_DIR") or ROOT / "data").resolve()  # same variable in pipeline.py, dbt and the API
LANDING = DATA / "landing"
BRONZE = DATA / "bronze"

ATTEMPTS = 3
T = TypeVar("T")


class LoadError(Exception):
    """The source answered, but not with what we need. The message says what is wrong."""


def with_retries(request: Callable[[], T], label: str, retry_on: tuple[type[Exception], ...]) -> T:
    """Runs a request, waiting longer after each network failure (30 s, 60 s)."""
    for attempt in range(1, ATTEMPTS + 1):
        try:
            return request()
        except retry_on as error:
            if attempt == ATTEMPTS:
                raise LoadError(f"{label}: no valid answer after {ATTEMPTS} attempts ({error!r})") from error
            wait = 30 * attempt
            print(f"  {label}: {error!r} (attempt {attempt}/{ATTEMPTS}); retrying in {wait} s", flush=True)
            time.sleep(wait)
    raise AssertionError("unreachable")


def with_audit(df: pd.DataFrame, source: str, request: str, now: datetime) -> pd.DataFrame:
    """Adds where each row came from. The only columns in bronze that the source did not send."""
    return df.assign(_source=source, _request=request, _ingested_at=now.isoformat())


def write_parquet(df: pd.DataFrame, target: Path) -> None:
    """Writes to a temporary file and swaps it in one step: never a half-written file."""
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + ".tmp")
    df.to_parquet(temporary, index=False)
    os.replace(temporary, target)


def empty_landing(folder: Path) -> None:
    """Landing is transient: call it only after everything went well."""
    shutil.rmtree(folder, ignore_errors=True)
