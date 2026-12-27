/**
 * Client of the read API (api/main.py). The only place of the app that talks to the backend:
 * if an endpoint changes, only this file does.
 */

/** Element set in OMM format (CCSDS), as served by /api/elements/current. */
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

/** One row of gold_fleet_monitoring.fleet_status. */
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
  perigee_altitude_km: number;
  apogee_altitude_km: number;
  inclination_deg: number;
  eccentricity: number;
  period_min: number;
  bstar: number;
}

/** One row of gold_core.fct_orbit_observation (the columns the app uses). */
export interface Measurement {
  norad_cat_id: number;
  epoch_utc: string;
  published_at_utc: string;
  publication_lag_hours: number;
  delta_t_hours: number | null;
  mean_altitude_km: number;
  delta_a_m: number | null;
  delta_a_rate_m_per_day: number | null;
  delta_v_equivalent_cm_s: number | null;
}

export interface Status {
  data_as_of_utc: string;
}

/** Definition of a column, from the semantic layer. */
export interface ColumnDefinition {
  column: string;
  type: string;
  definition: string | null;
  unit: string | null;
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
