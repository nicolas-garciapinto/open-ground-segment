"""
API de lectura sobre el warehouse: la capa de servicio.

Cualquier consumidor (la app web, y mañana un agente o un MCP) lee de aquí, nunca del fichero
directamente. Solo expone modelos de gold, y siempre en solo lectura.

Ejecutar desde la raíz del repositorio:
    uv run uvicorn api.main:app --reload --port 8000

Detalle importante: DuckDB solo admite un proceso escribiendo. Abrimos una conexión de solo lectura
POR PETICIÓN y la cerramos al terminar, así `dbt build` puede escribir entre una petición y otra.
Si dbt está escribiendo justo en ese momento, la API responde 503 en lugar de quedarse colgada.
"""
import os
from contextlib import contextmanager
from pathlib import Path

import duckdb
from datetime import datetime, timezone

from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import RedirectResponse

DATA = Path(os.environ.get("OGS_DATA_DIR") or Path(__file__).resolve().parents[1] / "data")
WAREHOUSE = DATA / "warehouse.duckdb"

app = FastAPI(title="open-ground-segment API", version="0.1.0")


@contextmanager
def conexion():
    try:
        con = duckdb.connect(str(WAREHOUSE), read_only=True)
    except duckdb.IOException as e:   # fichero bloqueado por dbt, o inexistente
        raise HTTPException(status_code=503, detail=f"Warehouse no disponible: {e}") from e
    try:
        yield con
    finally:
        con.close()


def filas(sql: str, params: list | None = None) -> list[dict]:
    with conexion() as con:
        rel = con.execute(sql, params or [])
        columnas = [c[0] for c in rel.description]
        return [dict(zip(columnas, fila)) for fila in rel.fetchall()]


@app.get("/", include_in_schema=False)
def raiz():
    return RedirectResponse("/docs")


@app.get("/api/status")
def status() -> dict:
    """Frescura del warehouse: última publicación cargada y cuándo se construyó el fichero."""
    fila = filas("select max(created_at_utc) as data_as_of from gold_fleet_monitoring.orbit_measurements")[0]
    built = datetime.fromtimestamp(WAREHOUSE.stat().st_mtime, tz=timezone.utc)
    return {"data_as_of_utc": fila["data_as_of"], "warehouse_built_at_utc": built.replace(tzinfo=None)}


@app.get("/api/measurements")
def measurements(
    days: int = Query(90, ge=1, le=3650, description="Días hacia atrás desde la última época de cada satélite"),
    norad: int | None = Query(None, description="Un satélite; sin él, toda la flota"),
) -> list[dict]:
    """Serie de medidas orbitales (gold_fleet_monitoring.orbit_measurements) en una ventana."""
    return filas("""
        with m as (
            select *, max(epoch_utc) over (partition by norad_cat_id) as last_epoch
            from gold_fleet_monitoring.orbit_measurements
            where ? is null or norad_cat_id = ?
        )
        select norad_cat_id, epoch_utc, created_at_utc, publication_lag_hours,
               delta_t_hours, mean_altitude_km, delta_a_m, delta_a_rate_m_per_day, delta_v_equivalent_cm_s
        from m
        where epoch_utc >= last_epoch - to_days(?)
        order by norad_cat_id, epoch_utc
    """, [norad, norad, days])


@app.get("/api/fleet")
def fleet() -> list[dict]:
    """Foto actual de la flota (gold_fleet_monitoring.fleet_status)."""
    return filas("select * from gold_fleet_monitoring.fleet_status order by mission, fleet_name")


@app.get("/api/elements/current")
def elements_current() -> list[dict]:
    """
    Último juego de elementos de cada satélite, en formato OMM (los nombres de campo del estándar CCSDS),
    listo para que el navegador lo propague con SGP4.
    """
    return filas("""
        select
            s.fleet_name                                   as "OBJECT_NAME",
            s.intl_designator                              as "OBJECT_ID",
            strftime(e.epoch_utc, '%Y-%m-%dT%H:%M:%S.%f')  as "EPOCH",
            e.mean_motion_rev_day                          as "MEAN_MOTION",
            e.eccentricity                                 as "ECCENTRICITY",
            e.inclination_deg                              as "INCLINATION",
            e.raan_deg                                     as "RA_OF_ASC_NODE",
            e.arg_of_perigee_deg                           as "ARG_OF_PERICENTER",
            e.mean_anomaly_deg                             as "MEAN_ANOMALY",
            0                                              as "EPHEMERIS_TYPE",
            'U'                                            as "CLASSIFICATION_TYPE",
            e.norad_cat_id                                 as "NORAD_CAT_ID",
            e.element_set_no                               as "ELEMENT_SET_NO",
            e.rev_at_epoch                                 as "REV_AT_EPOCH",
            e.bstar                                        as "BSTAR",
            e.mean_motion_dot                              as "MEAN_MOTION_DOT",
            e.mean_motion_ddot                             as "MEAN_MOTION_DDOT",
            s.mission                                      as "MISSION"
        from gold_core.orbital_elements_current e
        join gold_core.satellite_current s using (norad_cat_id)
        order by s.mission, s.fleet_name
    """)


@app.get("/api/dictionary/{schema}/{table}")
def dictionary(schema: str, table: str) -> list[dict]:
    """
    La capa semántica: definición de cada columna, tal como la escribió dbt (persist_docs).
    Solo se pueden consultar esquemas de gold.
    """
    if not schema.startswith("gold_"):
        raise HTTPException(status_code=404, detail="Solo se exponen esquemas de gold")
    resultado = filas("""
        select column_name as column, data_type as type, comment as definition
        from duckdb_columns()
        where schema_name = ? and table_name = ?
        order by column_index
    """, [schema, table])
    if not resultado:
        raise HTTPException(status_code=404, detail=f"No existe {schema}.{table}")
    return resultado
