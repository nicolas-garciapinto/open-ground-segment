"""Ingesta de clima espacial de GFZ Potsdam (Kp, ap, Ap, SN, F10.7 desde 1932).

La fuente es un único fichero de texto que GFZ regenera entero cada día y que
corrige hacia atrás (valores provisionales durante ~6 meses). Las correcciones
no nos interesan como historia: la propia fuente las conserva. Por eso bronce es
UNA tabla que se sobrescribe entera en cada carga.

El riesgo de pisar todo es que una descarga mala (cortada, una página de error)
borre la tabla buena. Antes de sobrescribir se valida el fichero; si algo no
cuadra, se para y bronce no se toca.

    uv run python ingestion/load_gfz.py                 # descarga y carga
    uv run python ingestion/load_gfz.py --file <ruta>   # carga un fichero local (pruebas, reproceso)
"""

from __future__ import annotations

import argparse
import os
import shutil
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from urllib.request import urlopen

import duckdb
import pandas as pd
import truststore

truststore.inject_into_ssl()  # valida certificados con el sistema (Windows), no con el bundle de Python

ROOT = Path(__file__).resolve().parents[1]
LANDING = ROOT / "data" / "landing" / "gfz"
BRONZE = ROOT / "data" / "bronze" / "gfz" / "kp_ap_f107"
BRONZE_FILE = BRONZE / "data.parquet"

URL = "https://kp.gfz.de/fileadmin/files_for_gfz_cms/Kp_ap_Ap_SN_F107_since_1932.txt"
TIMEOUT_S = 120

# Formato: https://kp.gfz.de/app/format/Kp_ap_Ap_SN_F107_format.txt
# 28 campos numéricos separados por espacios; -1 = hueco. Se guardan como texto, sin interpretar.
COLUMNS = (
    ["YYY", "MM", "DD", "DAYS", "DAYS_M", "BSR", "DB"]
    + [f"KP{i}" for i in range(1, 9)]
    + [f"AP{i}" for i in range(1, 9)]
    + ["AP_DAILY", "SN", "F107OBS", "F107ADJ", "D"]
)

FIRST_DAY = date(1932, 1, 1)
MAX_STALENESS_DAYS = 5  # si el último día del fichero es más viejo que esto, la fuente no se está actualizando


def download(stamp: str) -> Path:
    LANDING.mkdir(parents=True, exist_ok=True)
    target = LANDING / f"run={stamp}.txt"
    with urlopen(URL, timeout=TIMEOUT_S) as response:
        target.write_bytes(response.read())
    print(f"descargado {target.stat().st_size / 1e6:.2f} MB → {target.relative_to(ROOT)}")
    return target


def parse(path: Path) -> pd.DataFrame:
    rows = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip() or line.startswith("#"):
            continue
        fields = line.split()
        if len(fields) != len(COLUMNS):
            raise ValueError(f"línea {n}: {len(fields)} campos, se esperaban {len(COLUMNS)}")
        rows.append(fields)
    return pd.DataFrame(rows, columns=COLUMNS)


def validate(df: pd.DataFrame) -> None:
    """Para la carga si el fichero no parece el histórico completo y al día."""
    days = pd.to_datetime(df["YYY"] + "-" + df["MM"] + "-" + df["DD"], format="%Y-%m-%d").dt.date
    problems = []

    if days.iloc[0] != FIRST_DAY:
        problems.append(f"empieza el {days.iloc[0]}, no el {FIRST_DAY}: fichero incompleto")
    if not days.is_unique:
        problems.append("días repetidos")
    expected = (days.iloc[-1] - days.iloc[0]).days + 1
    if len(df) != expected:
        problems.append(f"{len(df)} días pero el rango tiene {expected}: faltan días")
    staleness = (date.today() - days.iloc[-1]).days
    if staleness > MAX_STALENESS_DAYS:
        problems.append(f"el último día es {days.iloc[-1]} ({staleness} días): la fuente no se actualiza")

    # La red de seguridad del sobrescrito: nunca cargar menos de lo que ya hay.
    if BRONZE_FILE.exists():
        with duckdb.connect() as con:
            previous = con.execute(f"select count(*) from read_parquet('{BRONZE_FILE.as_posix()}')").fetchall()[0][0]
        if len(df) < previous:
            problems.append(f"{len(df)} filas frente a {previous} en bronce: el fichero ha encogido")

    if problems:
        raise ValueError("validación fallida, bronce no se toca:\n  - " + "\n  - ".join(problems))
    print(f"validado: {len(df):,} días, {days.iloc[0]} → {days.iloc[-1]}")


def write_bronze(df: pd.DataFrame, downloaded_at: str) -> None:
    df = df.assign(_downloaded_at=downloaded_at)
    BRONZE.mkdir(parents=True, exist_ok=True)
    tmp = BRONZE / "data.parquet.tmp"
    with duckdb.connect() as con:
        con.register("gfz", df)
        con.execute(f"copy gfz to '{tmp.as_posix()}' (format parquet)")
    os.replace(tmp, BRONZE_FILE)  # atómico: o la tabla vieja o la nueva, nunca media
    print(f"bronce sobrescrito → {BRONZE_FILE.relative_to(ROOT)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--file", type=Path, help="fichero local en vez de descargar")
    args = parser.parse_args()

    now = datetime.now(timezone.utc)
    source = args.file or download(now.strftime("%Y%m%dT%H%M%SZ"))
    df = parse(source)
    validate(df)
    write_bronze(df, now.isoformat())

    # Landing es de paso: solo se borra si todo ha ido bien (si falla, queda para inspeccionar).
    if not args.file:
        shutil.rmtree(LANDING)


if __name__ == "__main__":
    try:
        main()
    except ValueError as error:
        sys.exit(f"ERROR: {error}")
