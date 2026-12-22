/**
 * Cliente de la API de lectura (api/main.py). Único punto de la app que habla con el backend:
 * si cambia un endpoint, solo se toca este fichero.
 */

/** Juego de elementos en formato OMM (CCSDS), tal como lo sirve /api/elements/current. */
export interface Omm {
  OBJECT_NAME: string;
  OBJECT_ID: string;
  EPOCH: string;
  MEAN_MOTION: number;
  ECCENTRICITY: number;
  INCLINATION: number;
  RA_OF_ASC_NODE: number;
  ARG_OF_PERICENTER: number;
  MEAN_ANOMALY: number;
  EPHEMERIS_TYPE: number;
  CLASSIFICATION_TYPE: string;
  NORAD_CAT_ID: number;
  ELEMENT_SET_NO: number;
  REV_AT_EPOCH: number;
  BSTAR: number;
  MEAN_MOTION_DOT: number;
  MEAN_MOTION_DDOT: number;
  MISSION: string;
}

/** Una fila de gold_fleet_monitoring.fleet_status. */
export interface FleetSatellite {
  norad_cat_id: number;
  fleet_name: string;
  intl_designator: string;
  program: string;
  mission: string;
  sensor: string;
  country_code: string;
  launch_date: string | null;
  is_in_orbit: boolean;
  last_epoch_utc: string;
  last_published_at_utc: string;
  mean_altitude_km: number;
  periapsis_alt_km: number;
  apoapsis_alt_km: number;
  inclination_deg: number;
  eccentricity: number;
  period_min: number;
  bstar: number;
}

/** Una fila de gold_fleet_monitoring.orbit_measurements (columnas que usa la app). */
export interface Measurement {
  norad_cat_id: number;
  epoch_utc: string;
  created_at_utc: string;
  publication_lag_hours: number;
  delta_t_hours: number | null;
  mean_altitude_km: number;
  delta_a_m: number | null;
  delta_a_rate_m_per_day: number | null;
  delta_v_equivalent_cm_s: number | null;
}

export interface Status {
  data_as_of_utc: string;
  warehouse_built_at_utc: string;
}

/** Definición de una columna, desde la capa semántica. */
export interface ColumnDefinition {
  column: string;
  type: string;
  definition: string | null;
}

async function getJson<T>(path: string): Promise<T> {
  const res = await fetch(path);
  if (!res.ok) {
    const detail = await res.text();
    throw new Error(`${path} → ${res.status}: ${detail}`);
  }
  return (await res.json()) as T;
}

export const api = {
  status: () => getJson<Status>("/api/status"),
  fleet: () => getJson<FleetSatellite[]>("/api/fleet"),
  currentElements: () => getJson<Omm[]>("/api/elements/current"),
  measurements: (days: number, norad?: number) =>
    getJson<Measurement[]>(`/api/measurements?days=${days}${norad ? `&norad=${norad}` : ""}`),
  dictionary: (schema: string, table: string) =>
    getJson<ColumnDefinition[]>(`/api/dictionary/${schema}/${table}`),
};
