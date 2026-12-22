/**
 * Datos compartidos entre vistas: la flota y sus órbitas se piden una vez por sesión.
 * Las medidas dependen de la vista y del rango, así que se piden en cada vista.
 */
import { api, type FleetSatellite } from "../api/client";
import { Orbit } from "../orbit/propagation";
import { missionColor } from "../lib/missions";

export interface FleetData {
  fleet: FleetSatellite[];
  orbits: Map<number, Orbit>;
}

let cached: Promise<FleetData> | null = null;

export function fleetData(): Promise<FleetData> {
  if (!cached) {
    cached = Promise.all([api.fleet(), api.currentElements()]).then(([fleet, elements]) => {
      // colores fijados por orden alfabético de misión: iguales entre vistas y sesiones
      [...new Set(fleet.map((f) => f.mission))].sort().forEach(missionColor);
      return { fleet, orbits: new Map(elements.map((omm) => [omm.NORAD_CAT_ID, new Orbit(omm)])) };
    });
    cached.catch(() => { cached = null; }); // si falla, el siguiente intento vuelve a pedir
  }
  return cached;
}
