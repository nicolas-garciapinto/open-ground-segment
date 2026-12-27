"""Writes an invented bronze, to build and test the whole platform without a Space-Track account.

    uv run python scripts/make_synthetic_bronze.py              # to data_synthetic/
    uv run python scripts/make_synthetic_bronze.py --out <dir>

Same files, columns and types as the real bronze, for every satellite of fleet.csv. The numbers are made up:
the orbits obey the physics the tests check, but nothing here (launch dates included) describes a real satellite.

  · Dates are relative to today, so the recency tests never expire: generate it again before each build.
  · Same day, same data: the random numbers have a fixed seed.
  · GFZ is written as the text file the source publishes and goes through the real loader.

Cases put in on purpose, one of each: an observation published twice with its epoch slightly moved, an element
set published before its epoch, a manoeuvre that raises the orbit, and a gap of several days.
"""

from __future__ import annotations

import argparse
import csv
import math
import os
import random
import shutil
import subprocess
import sys
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "ingestion"))
from common import with_audit, write_parquet  # noqa: E402

SEED = 20260101
HISTORY_DAYS = 45

# Same constants as transform/dbt_project.yml
MU = 398600.4418  # km3/s2
EARTH_RADIUS = 6378.137  # km
J2 = 1.08262668e-3
SUN_DEG_PER_DAY = 0.9856474  # what the plane of a sun-synchronous orbit turns

# Mission: altitude (km), inclination (None = sun-synchronous, deduced from the altitude), local time of the ascending node
ORBITS = {
    "Sentinel-1": (693, None, 18.0),
    "Sentinel-2": (786, None, 22.5),
    "Sentinel-3": (803, None, 22.0),
    "Sentinel-5P": (824, None, 13.5),
    "Sentinel-6": (1336, 66.0, 0.0),
    "Landsat": (703, None, 22.2),
    "PAZ": (510, None, 18.0),
}
DEFAULT_ORBIT = (600, None, 22.5)  # a mission that is not in the list

SAWTOOTH_M = 12  # the altitude is kept within ± this: it falls by drag and a small push brings it back
RAISE_M = 150  # the manoeuvre put in on purpose, well above the sawtooth
GAP_DAYS = 5

AP_OF_KP = [0, 2, 3, 4, 5, 6, 7, 9, 12, 15, 18, 22, 27, 32, 39, 48, 56, 67, 80, 94, 111, 132, 154, 179, 207, 236, 300, 400]
FIRST_GFZ_DAY = date(1932, 1, 1)
FIRST_F107_DAY = date(1947, 2, 14)


# --- Orbits -------------------------------------------------------------------------------------------------


def mean_motion(a_km: float) -> float:
    """Kepler's third law, in revolutions per day."""
    return math.sqrt(MU / a_km**3) * 86400 / (2 * math.pi)


def j2_rate(a_km: float) -> float:
    """What J2 turns an orbit of that size, in degrees per day, before the factor of the inclination."""
    return 1.5 * J2 * (EARTH_RADIUS / a_km) ** 2 * mean_motion(a_km) * 360


def publications(norad: int, mission: str, slot: int, now: datetime, cases: set[str]) -> list[dict]:
    """Every element set published of one satellite: its orbit, integrated from one epoch to the next."""
    rng = random.Random(f"{SEED}-{norad}")  # its own: adding a satellite does not change the others
    altitude, inclination, local_time = ORBITS.get(mission, DEFAULT_ORBIT)
    nominal = EARTH_RADIUS + altitude
    if inclination is None:
        inclination = math.degrees(math.acos(-SUN_DEG_PER_DAY / j2_rate(nominal)))
    decay_m_per_day = 5 * math.exp((510 - altitude) / 150)
    eccentricity = rng.uniform(0.0001, 0.0012)
    perigee = 90.0  # frozen orbit

    start = now - timedelta(days=HISTORY_DAYS)
    epoch = start + timedelta(hours=rng.uniform(0, 8))
    offset_m = rng.uniform(-SAWTOOTH_M, SAWTOOTH_M)
    raised_m = 0
    sun = 280.46 + SUN_DEG_PER_DAY * (epoch - datetime(2000, 1, 1, 12, tzinfo=timezone.utc)) / timedelta(days=1)
    raan = sun + (local_time - 12) * 15
    latitude = slot * 137.5  # argument of latitude: satellites of one mission do not fly on top of each other
    revolutions = 0.0

    published = []

    def publish(at: datetime, delay: timedelta, a: float, latitude: float) -> None:
        n = mean_motion(a)
        published.append({
            "epoch": at,
            "creation": at + delay,
            "a": a,
            "n": n,
            "eccentricity": eccentricity,
            "inclination": inclination + rng.gauss(0, 0.0003),
            "raan": raan % 360,
            "perigee": perigee,
            "anomaly": (latitude - perigee) % 360,
            "bstar": decay_m_per_day * 2e-5,
            "ndot": 1.5 * n / a * decay_m_per_day / 1000 / 2,  # half the derivative, as in a TLE
            "revolution": int(revolutions),
        })

    last = now - timedelta(hours=8)  # so that nothing is published in the future
    while epoch <= last:
        day = (epoch - start) / timedelta(days=1)
        if "raise" in cases and day >= HISTORY_DAYS * 0.6:
            raised_m = RAISE_M
        a = nominal + (offset_m + raised_m + rng.gauss(0, 1)) / 1000
        in_gap = "gap" in cases and 0 <= day - HISTORY_DAYS * 0.4 < GAP_DAYS
        if not in_gap:
            early = "before_epoch" in cases and day >= HISTORY_DAYS * 0.5
            publish(epoch, timedelta(hours=-6 if early else rng.uniform(2, 8)), a, latitude)
            if early:
                cases.discard("before_epoch")
            if "republished" in cases and day >= HISTORY_DAYS * 0.3:
                shift = 20  # seconds: below epoch_merge_tolerance_s
                publish(epoch + timedelta(seconds=shift), timedelta(days=1), a, latitude + shift * mean_motion(a) / 240)
                cases.discard("republished")

        step = timedelta(hours=rng.uniform(5, 11))
        days = step / timedelta(days=1)
        cosine = math.cos(math.radians(inclination))
        epoch += step
        latitude += (mean_motion(a) * 360 + j2_rate(a) * (2.5 * cosine**2 - 0.5)) * days
        raan -= j2_rate(a) * cosine * days
        revolutions += mean_motion(a) * days
        offset_m -= decay_m_per_day * days
        if offset_m < -SAWTOOTH_M:
            offset_m += 2 * SAWTOOTH_M
    return published


def write_spacetrack(bronze: Path, now: datetime) -> int:
    with open(ROOT / "transform" / "seeds" / "fleet.csv", newline="", encoding="utf-8") as f:
        fleet = list(csv.DictReader(f))
    cases: dict[int, set[str]] = {i: set() for i in range(len(fleet))}
    for i, case in enumerate(["republished", "before_epoch", "raise", "gap"]):
        cases[i % len(fleet)].add(case)

    launch = (now - timedelta(days=HISTORY_DAYS + 10)).date()
    gp_id = 900_000_000
    catalogue, total = [], 0
    for i, satellite in enumerate(fleet):
        norad, name = int(satellite["norad_cat_id"]), satellite["fleet_name"]
        designator = f"{launch.year}-{norad % 1000:03d}A"
        rows = []
        for p in publications(norad, satellite["mission"], i, now, cases[i]):
            gp_id += 1
            a, e = p["a"], p["eccentricity"]
            rows.append({
                "CCSDS_OMM_VERS": "3.0",
                "COMMENT": "SYNTHETIC DATA",
                "CREATION_DATE": p["creation"].strftime("%Y-%m-%dT%H:%M:%S"),
                "ORIGINATOR": "SYNTHETIC",
                "OBJECT_NAME": name,
                "OBJECT_ID": designator,
                "CENTER_NAME": "EARTH",
                "REF_FRAME": "TEME",
                "TIME_SYSTEM": "UTC",
                "MEAN_ELEMENT_THEORY": "SGP4",
                "EPOCH": p["epoch"].strftime("%Y-%m-%dT%H:%M:%S.%f"),
                "MEAN_MOTION": f"{p['n']:.8f}",
                "ECCENTRICITY": f"{e:.8f}",
                "INCLINATION": f"{p['inclination']:.4f}",
                "RA_OF_ASC_NODE": f"{p['raan']:.4f}",
                "ARG_OF_PERICENTER": f"{p['perigee']:.4f}",
                "MEAN_ANOMALY": f"{p['anomaly']:.4f}",
                "EPHEMERIS_TYPE": "0",
                "CLASSIFICATION_TYPE": "U",
                "NORAD_CAT_ID": str(norad),
                "ELEMENT_SET_NO": "999",
                "REV_AT_EPOCH": str(p["revolution"]),
                "BSTAR": f"{p['bstar']:.14f}",
                "MEAN_MOTION_DOT": f"{p['ndot']:.8f}",
                "MEAN_MOTION_DDOT": "0.0000000000000",
                "SEMIMAJOR_AXIS": f"{a:.3f}",
                "PERIOD": f"{1440 / p['n']:.3f}",
                "APOAPSIS": f"{a * (1 + e) - EARTH_RADIUS:.3f}",
                "PERIAPSIS": f"{a * (1 - e) - EARTH_RADIUS:.3f}",
                "OBJECT_TYPE": "PAYLOAD",
                "RCS_SIZE": "LARGE",
                "COUNTRY_CODE": "TBD",
                "LAUNCH_DATE": launch.isoformat(),
                "SITE": "TBD",
                "DECAY_DATE": None,
                "FILE": "0",
                "GP_ID": str(gp_id),
                "TLE_LINE0": f"0 {name}",
                "TLE_LINE1": "synthetic",  # nothing reads the TLE lines: the elements are above
                "TLE_LINE2": "synthetic",
            })
        df = pd.DataFrame(rows).sort_values(["CREATION_DATE", "GP_ID"], ignore_index=True)
        df = with_audit(df, "synthetic", "make_synthetic_bronze.py", now)
        for month, part in df.groupby(df["CREATION_DATE"].str[:7]):
            folder = bronze / "spacetrack" / "gp_history" / f"norad={norad}" / f"creation_month={month}"
            write_parquet(part, folder / "part.parquet")
        total += len(df)

        latest = rows[-1]
        catalogue.append({
            "INTLDES": designator,
            "NORAD_CAT_ID": str(norad),
            "OBJECT_TYPE": "PAYLOAD",
            "SATNAME": name,
            "COUNTRY": "TBD",
            "LAUNCH": launch.isoformat(),
            "SITE": "TBD",
            "DECAY": None,
            "PERIOD": f"{float(latest['PERIOD']):.2f}",
            "INCLINATION": f"{float(latest['INCLINATION']):.2f}",
            "APOGEE": f"{float(latest['APOAPSIS']):.0f}",
            "PERIGEE": f"{float(latest['PERIAPSIS']):.0f}",
            "COMMENT": None,
            "COMMENTCODE": None,
            "RCSVALUE": "0",
            "RCS_SIZE": "LARGE",
            "FILE": "0",
            "LAUNCH_YEAR": str(launch.year),
            "LAUNCH_NUM": str(norad % 1000),
            "LAUNCH_PIECE": "A",
            "CURRENT": "Y",
            "OBJECT_NAME": name,
            "OBJECT_ID": designator,
            "OBJECT_NUMBER": str(norad),
        })
    snapshot = with_audit(pd.DataFrame(catalogue), "synthetic", "make_synthetic_bronze.py", now)
    write_parquet(snapshot, bronze / "spacetrack" / "satcat" / f"snapshot_date={now.date()}" / "part.parquet")
    print(f"spacetrack: {len(fleet)} satellites, {total} element sets, {HISTORY_DAYS} days until {now.date()}")
    return total


# --- Space weather ------------------------------------------------------------------------------------------


def gfz_text(today: date) -> str:
    """The file GFZ publishes: 28 fields per day since 1932, -1 for what is missing. Until yesterday.
    Format: https://kp.gfz.de/app/format/Kp_ap_Ap_SN_F107_format.txt"""
    rng = random.Random(SEED)
    lines = [
        "# SYNTHETIC DATA in the format of Kp_ap_Ap_SN_F107_since_1932.txt. Not the indices of GFZ Potsdam.",
        "#YYY MM DD  days  days_m  Bsr dB    Kp1    Kp2    Kp3    Kp4    Kp5    Kp6    Kp7    Kp8"
        "  ap1  ap2  ap3  ap4  ap5  ap6  ap7  ap8    Ap  SN F10.7obs F10.7adj D",
    ]
    activity = 6.0  # Kp in thirds, 0 to 27: it drifts back to quiet, with a storm now and then
    for n in range((today - FIRST_GFZ_DAY).days):
        day = FIRST_GFZ_DAY + timedelta(days=n)
        if rng.random() < 0.01:
            activity += rng.uniform(8, 20)
        kp = []
        for _ in range(8):
            activity = max(0.0, 6 + (activity - 6) * 0.9 + rng.gauss(0, 1.8))
            kp.append(min(27, round(activity)))
        ap = [AP_OF_KP[k] for k in kp]

        cycle = 0.5 - 0.5 * math.cos(2 * math.pi * n / (11 * 365.25))
        sunspots = round(max(0, 150 * cycle + rng.gauss(0, 15)))
        adjusted = max(64, 68 + 130 * cycle + 15 * math.sin(2 * math.pi * n / 27) + rng.gauss(0, 4))
        distance = 1 - 0.0167 * math.cos(2 * math.pi * (day.timetuple().tm_yday - 4) / 365.25)  # Sun-Earth, in AU
        observed = adjusted / distance**2
        if day < FIRST_F107_DAY or rng.random() < 0.002:
            observed = adjusted = -1

        age = (today - day).days
        definitive = 2 if age > 180 else 1 if age > 55 else 0
        rotation, rotation_day = divmod((day - date(1832, 2, 8)).days, 27)
        lines.append(
            f"{day:%Y %m %d} {n:5d} {n + 0.5:7.1f} {rotation + 1:4d} {rotation_day + 1:2d} "
            + " ".join(f"{k / 3:6.3f}" for k in kp) + " "
            + " ".join(f"{value:4d}" for value in ap)
            + f" {round(sum(ap) / 8):5d} {sunspots:3d} {observed:8.1f} {adjusted:8.1f} {definitive}"
        )
    return "\n".join(lines) + "\n"


# ------------------------------------------------------------------------------------------------------------


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=ROOT / "data_synthetic", help="default: data_synthetic/")
    out = parser.parse_args().out.resolve()

    # It starts from scratch, so it only deletes a bronze that it wrote itself.
    marker = out / "SYNTHETIC.txt"
    if (out / "bronze").exists() and not marker.exists():
        sys.exit(f"ERROR: {out} already has a bronze that was not made by this script; choose another folder")
    out.mkdir(parents=True, exist_ok=True)
    marker.write_text("Invented data, written by scripts/make_synthetic_bronze.py\n", encoding="utf-8")
    shutil.rmtree(out / "bronze", ignore_errors=True)

    now = datetime.combine(datetime.now(timezone.utc).date(), time(), tzinfo=timezone.utc)
    write_spacetrack(out / "bronze", now)

    gfz_file = out / "gfz_synthetic.txt"
    gfz_file.write_text(gfz_text(now.date()), encoding="utf-8")
    loader = [sys.executable, str(ROOT / "ingestion" / "load_gfz.py"), "--file", str(gfz_file)]
    sys.stdout.flush()
    sys.exit(subprocess.run(loader, env={**os.environ, "OGS_DATA_DIR": str(out)}).returncode)


if __name__ == "__main__":
    main()
