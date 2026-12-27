/**
 * Data shared between views: the fleet and its orbits are requested once per session.
 * Measurements depend on the view and the range, so each view requests its own.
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
      // colours assigned in alphabetical order of mission: the same between views and sessions
      [...new Set(fleet.map((f) => f.mission))].sort().forEach(missionColor);
      return { fleet, orbits: new Map(elements.map((omm) => [omm.NORAD_CAT_ID, new Orbit(omm)])) };
    });
    cached.catch(() => { cached = null; }); // if it fails, the next attempt asks again
  }
  return cached;
}
