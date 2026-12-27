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
    """Data freshness: the last publication loaded."""
    return filas("select max(published_at_utc) as data_as_of_utc from gold_core.fct_orbit_observation")[0]


@app.get("/api/measurements")
def measurements(
    days: int = Query(90, ge=1, le=36500, description="Días hacia atrás desde la última época de cada satélite"),
    norad: int | None = Query(None, description="Un satélite; sin él, toda la flota"),
) -> list[dict]:
    """Series of orbit measurements (gold_core.fct_orbit_observation) in a window."""
    return filas("""
        with m as (
            select *, max(epoch_utc) over (partition by norad_cat_id) as last_epoch
            from gold_core.fct_orbit_observation
            where ? is null or norad_cat_id = ?
        )
        select norad_cat_id, epoch_utc, published_at_utc, publication_lag_hours,
               delta_t_hours, mean_altitude_km, delta_a_m, delta_a_rate_m_per_day, delta_v_equivalent_cm_s
        from m
        where epoch_utc >= last_epoch - to_days(?)
        order by norad_cat_id, epoch_utc
    """, [norad, norad, days])


@app.get("/api/fleet")
def fleet() -> list[dict]:
    """Foto actual de la flota (gold_fleet_monitoring.fleet_status)."""
    return filas("""
        select norad_cat_id, fleet_name, catalog_name, intl_designator, program, mission, sensor,
               country_code, launch_site, launch_date, is_in_orbit, notes,
               last_epoch_utc, last_published_at_utc,
               mean_altitude_km, perigee_altitude_km, apogee_altitude_km,
               inclination_deg, eccentricity, period_min, bstar
        from gold_fleet_monitoring.fleet_status
        order by mission, fleet_name
    """)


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
        from gold_core.fct_orbit_observation e
        join gold_core.dim_satellite s using (norad_cat_id)
        qualify row_number() over (partition by e.norad_cat_id order by e.epoch_utc desc) = 1
        order by s.mission, s.fleet_name
    """)


@app.get("/api/dictionary/{schema}/{table}")
def dictionary(schema: str, table: str) -> list[dict]:
    """
    The semantic layer: definition and unit of each column (gold_core.semantic_column, written by dbt).
    Only gold schemas can be queried.
    """
    if not schema.startswith("gold_"):
        raise HTTPException(status_code=404, detail="Solo se exponen esquemas de gold")
    resultado = filas("""
        select c.column_name as column, c.data_type as type, s.definition, s.unit
        from duckdb_columns() c
        left join gold_core.semantic_column s using (schema_name, table_name, column_name)
        where c.schema_name = ? and c.table_name = ?
        order by c.column_index
    """, [schema, table])
    if not resultado:
        raise HTTPException(status_code=404, detail=f"No existe {schema}.{table}")
    return resultado
