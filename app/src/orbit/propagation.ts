/**
 * Orbit propagation in the browser with SGP4 (satellite.js).
 *
 * From the latest element set of a satellite, it computes where it is at any instant.
 * It is the model Space-Track fits the elements with, so it is the right one to use them.
 * Accuracy degrades away from the epoch: a few km per day, more in satellites that manoeuvre.
 */
import * as satellite from "satellite.js";
import type { Omm } from "../api/client";

export interface GeoPosition {
  lat: number;     // degrees
  lng: number;     // degrees
  altKm: number;   // altitude over the ellipsoid, km
}

export class Orbit {
  readonly noradId: number;
  readonly name: string;
  readonly mission: string;
  readonly epoch: Date;
  private readonly satrec: satellite.SatRec;

  constructor(omm: Omm) {
    this.noradId = omm.NORAD_CAT_ID;
    this.name = omm.OBJECT_NAME;
    this.mission = omm.MISSION;
    this.epoch = new Date(omm.EPOCH + "Z");
    // satellite.js expects the OMM as it is; extra fields (MISSION) are ignored.
    this.satrec = satellite.json2satrec(omm as unknown as satellite.OMMJsonObject);
  }

  /** Geodetic position at an instant, or null if SGP4 does not converge. */
  positionAt(date: Date): GeoPosition | null {
    const pv = satellite.propagate(this.satrec, date);
    if (!pv || typeof pv.position === "boolean" || !pv.position) return null;
    const geo = satellite.eciToGeodetic(pv.position, satellite.gstime(date));
    return {
      lat: satellite.degreesLat(geo.latitude),
      lng: satellite.degreesLong(geo.longitude),
      altKm: geo.height,
    };
  }

  /** Track between two instants, sampled every `stepSeconds`. */
  track(from: Date, to: Date, stepSeconds = 30): GeoPosition[] {
    const points: GeoPosition[] = [];
    for (let t = from.getTime(); t <= to.getTime(); t += stepSeconds * 1000) {
      const p = this.positionAt(new Date(t));
      if (p) points.push(p);
    }
    return points;
  }

  /** Hours since the epoch: how far the elements are being stretched. */
  hoursSinceEpoch(now: Date): number {
    return (now.getTime() - this.epoch.getTime()) / 3_600_000;
  }
}
