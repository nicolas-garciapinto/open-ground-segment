"""
Ingesta de Space-Track a bronce, por satélite y por días, incremental e idempotente.

Idea
----
Bronce es el registro de lo que Space-Track ha PUBLICADO para cada satélite.
Cada satélite es independiente: tiene su propia marca de agua (el último día
de publicación que tiene cargado), así que añadir un satélite a la flota solo
carga la historia de ese satélite, y recargar uno no toca a los demás.

Dos granularidades distintas, a propósito:
  · Lo que se PIDE y se reescribe: satélite × día de publicación.
  · Cómo se GUARDA: una partición por satélite y mes (norad=/creation_month=).
    Particionar por día serían ~70.000 ficheros diminutos que DuckDB tendría que
    abrir en cada lectura. Al escribir se fusiona: los días que trae la respuesta
    sustituyen a los que había; el resto del mes se conserva.

Las claves de partición no se llaman como columnas (DuckDB no distingue
mayúsculas: NORAD_CAT_ID y norad_cat_id chocarían).

Modos
-----
  uv run python ingestion/load_spacetrack.py
      Incremental. Cada satélite desde su último día cargado (pudo quedar a medias).
      Un satélite sin nada cargado (recién añadido a la flota) carga toda su
      historia, desde su fecha de lanzamiento.
  uv run python ingestion/load_spacetrack.py --norad 43215 --norad 39634
      Lo mismo, solo para esos satélites.
  uv run python ingestion/load_spacetrack.py --desde 2024-05-01 [--hasta 2024-05-31] [--norad ...]
      Reescribe esos días de publicación (todos los satélites o los indicados).

Salida
------
  data/landing/spacetrack/<clase>/run=<marca>.json                         zona de carga: se vacía al terminar bien
  data/bronze/spacetrack/gp_history/norad=<id>/creation_month=AAAA-MM/part.parquet
  data/bronze/spacetrack/satcat/snapshot_date=AAAA-MM-DD/part.parquet
"""
import argparse
import csv
import json
import os
import shutil
import time
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

import httpx2
import pandas as pd
import spacetrack.operators as op
from dotenv import load_dotenv
from spacetrack import SpaceTrackClient

RAIZ = Path(__file__).resolve().parents[1]
FLOTA = RAIZ / "transform" / "seeds" / "fleet.csv"
LANDING = RAIZ / "data" / "landing" / "spacetrack"  # zona de carga temporal: el histórico ya lo guarda Space-Track
BRONCE = RAIZ / "data" / "bronze" / "spacetrack"
GP = BRONCE / "gp_history"

# Tamaño de cada petición. Buscar por CREATION_DATE es lento en Space-Track, así que se trocea:
DIAS_POR_PETICION_GRUPO = 7      # varios satélites a la vez (el incremental diario)
DIAS_POR_PETICION_SATELITE = 365  # un satélite solo (su historia): ~1.500 juegos al año
PAUSA_S = 3              # Space-Track limita a 30 peticiones/minuto y 300/hora
TIMEOUT_S = 180          # el cliente trae 30 s por defecto; una consulta al histórico puede tardar más
REINTENTOS = 3


def leer_norads() -> list[int]:
    with open(FLOTA, newline="", encoding="utf-8") as f:
        return [int(fila["norad_cat_id"]) for fila in csv.DictReader(f)]


def ultimo_dia_cargado(norad: int) -> date | None:
    """La marca de agua de cada satélite es su propio dato: el último día de su mes más reciente."""
    meses = sorted((GP / f"norad={norad}").glob("creation_month=*/part.parquet"))
    if not meses:
        return None
    dias = pd.read_parquet(meses[-1], columns=["CREATION_DATE"])["CREATION_DATE"].str[:10]
    return date.fromisoformat(dias.max())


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


def fusionar_particion(carpeta: Path, nuevo: pd.DataFrame) -> None:
    """Los días que trae la respuesta sustituyen a los que había; los demás días del mes se quedan.
    Un día que no viene en la respuesta no se toca: no borramos datos por una respuesta vacía."""
    destino = carpeta / "part.parquet"
    if destino.exists():
        viejo = pd.read_parquet(destino)
        dias_nuevos = set(nuevo["CREATION_DATE"].str[:10])
        viejo = viejo[~viejo["CREATION_DATE"].str[:10].isin(dias_nuevos)]
        nuevo = pd.concat([viejo, nuevo], ignore_index=True)
    sobrescribir_particion(carpeta, nuevo.sort_values(["CREATION_DATE", "GP_ID"], ignore_index=True))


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


def cargar_satcat(st: SpaceTrackClient, norads: list[int], hoy: date, marca: str, ahora: str) -> dict[int, date]:
    """Foto diaria del catálogo. Devuelve la fecha de lanzamiento de cada satélite: ahí empieza su historia."""
    registros = st.satcat(norad_cat_id=norads, current="Y")
    guardar_landing("satcat", marca, registros)
    df = auditar(pd.DataFrame(registros), f"satcat norad_cat_id={len(norads)} ids", ahora)
    sobrescribir_particion(BRONCE / "satcat" / f"snapshot_date={hoy}", df)
    faltan = set(norads) - {int(r["NORAD_CAT_ID"]) for r in registros}
    print(f"satcat: {len(registros)} satélites" + (f"  ¡FALTAN {sorted(faltan)}!" if faltan else ""))
    return {int(r["NORAD_CAT_ID"]): date.fromisoformat(r["LAUNCH"]) for r in registros if r.get("LAUNCH")}


def planificar(norads: list[int], lanzamientos: dict[int, date], desde: date | None, hoy: date) -> dict[date, list[int]]:
    """Desde qué día hay que pedir cada satélite. Agrupa los que empiezan el mismo día para pedirlos juntos."""
    plan: dict[date, list[int]] = defaultdict(list)
    for norad in norads:
        if desde:
            inicio = desde
        else:
            inicio = ultimo_dia_cargado(norad) or lanzamientos.get(norad)
            if inicio is None:
                print(f"  {norad}: sin datos ni fecha de lanzamiento; se omite")
                continue
        plan[inicio].append(norad)
    for inicio, grupo in sorted(plan.items()):
        print(f"  desde {inicio}: {grupo}")
    return plan


def cargar_gp_history(st: SpaceTrackClient, norads: list[int], desde: date, hasta: date, marca: str, ahora: str) -> None:
    dias_por_peticion = DIAS_POR_PETICION_SATELITE if len(norads) == 1 else DIAS_POR_PETICION_GRUPO
    inicio = desde
    while inicio <= hasta:
        fin = min(inicio + timedelta(days=dias_por_peticion - 1), hasta)
        # Intervalo semiabierto [inicio, fin + 1 día): incluye el día "fin" entero
        rango = op.inclusive_range(inicio, fin + timedelta(days=1))
        registros = pedir_con_reintentos(
            lambda: st.gp_history(norad_cat_id=norads, creation_date=rango, orderby="creation_date asc", timeout=TIMEOUT_S),
            f"gp_history {inicio}..{fin}",
        )
        guardar_landing("gp_history", f"{marca}_{inicio}_{fin}_{norads[0]}", registros)

        df = pd.DataFrame(registros)
        if not df.empty:
            # El rango inclusivo puede traer filas justo a las 00:00:00 del día siguiente: fuera
            df = df[df["CREATION_DATE"].str[:10] <= fin.isoformat()]
        peticion = f"gp_history norad_cat_id={','.join(map(str, norads))} creation_date={inicio}..{fin}"

        if not df.empty:
            df = auditar(df, peticion, ahora)
            claves = [df["NORAD_CAT_ID"].astype(int), df["CREATION_DATE"].str[:7]]
            for (norad, mes), del_mes in df.groupby(claves):
                fusionar_particion(GP / f"norad={norad}" / f"creation_month={mes}", del_mes)
        print(f"  {inicio} → {fin}  {len(df):>6} juegos  ({len(norads)} satélites)")
        inicio = fin + timedelta(days=1)
        time.sleep(PAUSA_S)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--norad", type=int, action="append", help="solo este satélite (repetible); por defecto, toda la flota")
    parser.add_argument("--desde", type=date.fromisoformat, help="reescribe desde este día de publicación (AAAA-MM-DD)")
    parser.add_argument("--hasta", type=date.fromisoformat, help="hasta este día incluido (por defecto, hoy)")
    args = parser.parse_args()

    hoy = datetime.now(timezone.utc).date()
    hasta = args.hasta or hoy
    flota = leer_norads()
    norads = args.norad or flota
    fuera = set(norads) - set(flota)
    if fuera:
        print(f"Aviso: {sorted(fuera)} no están en la flota (fleet.csv): se cargan, pero silver los ignorará")

    load_dotenv(RAIZ / ".env")
    ahora = datetime.now(timezone.utc).isoformat()
    marca = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

    with SpaceTrackClient(identity=os.environ["SPACETRACK_USER"], password=os.environ["SPACETRACK_PASSWORD"]) as st:
        # La foto del catálogo es siempre de toda la flota: una foto parcial pisaría la del día
        lanzamientos = cargar_satcat(st, sorted(set(flota) | set(norads)), hoy, marca, ahora)
        print(f"Plan ({'reescritura' if args.desde else 'incremental'}) hasta {hasta}:")
        for inicio, grupo in sorted(planificar(norads, lanzamientos, args.desde, hoy).items()):
            if (hasta - inicio).days > 31:
                # Un tramo largo (historia, reescritura amplia) va satélite a satélite, en trozos de un año
                for norad in grupo:
                    cargar_gp_history(st, [norad], inicio, hasta, marca, ahora)
            else:
                cargar_gp_history(st, grupo, inicio, hasta, marca, ahora)

    # Solo si todo ha ido bien: el bronce ya tiene los datos, la zona de carga sobra
    shutil.rmtree(LANDING, ignore_errors=True)
    print("Listo.")


if __name__ == "__main__":
    main()
