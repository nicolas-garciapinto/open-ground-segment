"""
Ingesta de Space-Track a bronce, incremental e idempotente.

Idea
----
Bronce es el registro de lo que Space-Track ha PUBLICADO, día a día.
Particionamos por día de publicación (carpeta creation_day=, sacada de CREATION_DATE;
no se llama igual que la columna porque DuckDB no distingue mayúsculas y chocarían) y, en cada ejecución,
sobrescribimos enteras las particiones de los días que volvemos a pedir
(patrón "insert overwrite"). Así:
  · Ejecutarlo dos veces no duplica nada (idempotente).
  · Las republicaciones de épocas antiguas entran solas: se publican un día
    concreto y caen en la partición de ese día.
  · Un día ya cerrado no cambia, así que solo hace falta volver a pedir
    el último día cargado (que pudo quedar a medias) y los siguientes.

Modos
-----
  uv run python ingestion/load_spacetrack.py                  # incremental: desde el último día cargado
  uv run python ingestion/load_spacetrack.py --desde 2026-09-20  # backfill: reescribe desde esa fecha
Si no hay nada cargado y no pasas --desde, carga los últimos 90 días.

Salida
------
  data/landing/spacetrack/<clase>/run=<marca>.json                 zona de carga: se vacía al terminar bien
  data/bronze/spacetrack/gp_history/creation_day=AAAA-MM-DD/part.parquet
  data/bronze/spacetrack/satcat/snapshot_date=AAAA-MM-DD/part.parquet
"""
import argparse
import csv
import json
import os
import shutil
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import time

import httpx2
import pandas as pd
import spacetrack.operators as op
from dotenv import load_dotenv
from spacetrack import SpaceTrackClient

RAIZ = Path(__file__).resolve().parents[1]
FLOTA = RAIZ / "transform" / "seeds" / "fleet.csv"
LANDING = RAIZ / "data" / "landing" / "spacetrack"  # zona de carga temporal: el histórico ya lo guarda Space-Track
BRONCE = RAIZ / "data" / "bronze" / "spacetrack"
DIAS_POR_PETICION = 7    # trozos pequeños: buscar por CREATION_DATE en el histórico es lento en Space-Track
TIMEOUT_S = 180          # el cliente trae 30 s por defecto; una consulta al histórico puede tardar más
REINTENTOS = 3
DIAS_POR_DEFECTO = 90    # primera carga si no hay nada


def leer_norads() -> list[int]:
    with open(FLOTA, newline="", encoding="utf-8") as f:
        return [int(fila["norad_cat_id"]) for fila in csv.DictReader(f)]


def ultimo_dia_cargado() -> date | None:
    """La marca de agua es el propio dato: la partición más reciente que existe."""
    carpeta = BRONCE / "gp_history"
    dias = [p.name.split("=")[1] for p in carpeta.glob("creation_day=*") if (p / "part.parquet").exists()]
    return date.fromisoformat(max(dias)) if dias else None


def guardar_landing(clase: str, marca: str, registros: list[dict]) -> None:
    """Deja la respuesta tal cual llegó. Si la ejecución falla, aquí queda lo recibido para investigarlo."""
    carpeta = LANDING / clase
    carpeta.mkdir(parents=True, exist_ok=True)
    (carpeta / f"run={marca}.json").write_text(json.dumps(registros), encoding="utf-8")


def sobrescribir_particion(carpeta: Path, df: pd.DataFrame) -> None:
    """Escribe en un temporal y lo cambia de sitio de golpe: nunca queda una partición a medias."""
    carpeta.mkdir(parents=True, exist_ok=True)
    temporal = carpeta / "part.parquet.tmp"
    df.to_parquet(temporal, index=False)
    os.replace(temporal, carpeta / "part.parquet")


def auditar(df: pd.DataFrame, peticion: str, ahora: str) -> pd.DataFrame:
    df = df.copy()
    df["_source"] = "space-track"
    df["_request"] = peticion
    df["_ingested_at"] = ahora
    return df


def pedir_con_reintentos(peticion, descripcion: str):
    """Reintenta si se agota el tiempo, esperando cada vez más (30 s, 60 s...)."""
    for intento in range(1, REINTENTOS + 1):
        try:
            return peticion()
        except httpx2.TimeoutException:
            if intento == REINTENTOS:
                raise
            espera = 30 * intento
            print(f"  {descripcion}: sin respuesta en {TIMEOUT_S} s (intento {intento}/{REINTENTOS}); reintento en {espera} s")
            time.sleep(espera)


def cargar_satcat(st: SpaceTrackClient, norads: list[int], hoy: date, marca: str, ahora: str) -> None:
    registros = st.satcat(norad_cat_id=norads, current="Y")
    guardar_landing("satcat", marca, registros)
    df = auditar(pd.DataFrame(registros), f"satcat norad_cat_id={len(norads)} ids", ahora)
    sobrescribir_particion(BRONCE / "satcat" / f"snapshot_date={hoy}", df)
    faltan = set(norads) - {int(r["NORAD_CAT_ID"]) for r in registros}
    print(f"satcat: {len(registros)} satélites" + (f"  ¡FALTAN {sorted(faltan)}!" if faltan else ""))


def cargar_gp_history(st: SpaceTrackClient, norads: list[int], desde: date, hasta: date, marca: str, ahora: str) -> None:
    inicio = desde
    while inicio <= hasta:
        fin = min(inicio + timedelta(days=DIAS_POR_PETICION - 1), hasta)
        # Intervalo semiabierto [inicio, fin + 1 día): incluye el día "fin" entero
        rango = op.inclusive_range(inicio, fin + timedelta(days=1))
        registros = pedir_con_reintentos(
            lambda: st.gp_history(norad_cat_id=norads, creation_date=rango, orderby="creation_date asc", timeout=TIMEOUT_S),
            f"gp_history {inicio}..{fin}",
        )
        guardar_landing("gp_history", f"{marca}_{inicio}_{fin}", registros)

        df = pd.DataFrame(registros)
        if not df.empty:
            df["_dia"] = df["CREATION_DATE"].str[:10]
            # El rango inclusivo puede traer filas justo a las 00:00:00 del día siguiente: fuera
            df = df[df["_dia"] <= fin.isoformat()]
        peticion = f"gp_history creation_date={inicio}..{fin}"

        dia = inicio
        while dia <= fin:
            del_dia = df[df["_dia"] == dia.isoformat()].drop(columns="_dia") if not df.empty else df
            if len(del_dia):
                sobrescribir_particion(BRONCE / "gp_history" / f"creation_day={dia}", auditar(del_dia, peticion, ahora))
            # Un día sin publicaciones no toca nada: preferimos no borrar datos por una respuesta vacía
            print(f"  {dia}  {len(del_dia):>4} juegos")
            dia += timedelta(days=1)
        inicio = fin + timedelta(days=1)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--desde", type=date.fromisoformat, help="backfill: reescribe desde esta fecha (AAAA-MM-DD)")
    args = parser.parse_args()

    hoy = datetime.now(timezone.utc).date()
    ultimo = ultimo_dia_cargado()
    if args.desde:
        desde, modo = args.desde, "backfill"
    elif ultimo:
        desde, modo = ultimo, "incremental"   # el último día pudo quedar a medias: se vuelve a pedir
    else:
        desde, modo = hoy - timedelta(days=DIAS_POR_DEFECTO), "primera carga"
    print(f"Modo {modo}: días de publicación {desde} → {hoy}")

    load_dotenv(RAIZ / ".env")
    norads = leer_norads()
    ahora = datetime.now(timezone.utc).isoformat()
    marca = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

    with SpaceTrackClient(identity=os.environ["SPACETRACK_USER"], password=os.environ["SPACETRACK_PASSWORD"]) as st:
        cargar_satcat(st, norads, hoy, marca, ahora)
        cargar_gp_history(st, norads, desde, hoy, marca, ahora)

    # Solo si todo ha ido bien: el bronce ya tiene los datos, la zona de carga sobra
    shutil.rmtree(LANDING, ignore_errors=True)
    print("Listo.")


if __name__ == "__main__":
    main()
