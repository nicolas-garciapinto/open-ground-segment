/**
 * Propagación orbital en el navegador con SGP4 (satellite.js).
 *
 * A partir del último juego de elementos de un satélite, calcula dónde está en cualquier instante.
 * Es el mismo modelo con el que Space-Track ajusta los elementos, así que es el correcto para usarlos.
 * La precisión se degrada al alejarse de la época: unos km por día, más en satélites que maniobran.
 */
import * as satellite from "satellite.js";
import type { Omm } from "../api/client";

export interface GeoPosition {
  lat: number;     // grados
  lng: number;     // grados
  altKm: number;   // altura sobre el elipsoide, km
}

export class Orbit {
  readonly noradId: number;
  readonly name: string;
  readonly mission: string;
  readonly epoch: Date;
  readonly periodMin: number;
  private readonly satrec: satellite.SatRec;

  constructor(omm: Omm) {
    this.noradId = omm.NORAD_CAT_ID;
    this.name = omm.OBJECT_NAME;
    this.mission = omm.MISSION;
    this.epoch = new Date(omm.EPOCH + "Z");
    this.periodMin = 1440 / omm.MEAN_MOTION;
    // satellite.js espera el OMM tal cual; los campos extra (MISSION) se ignoran.
    this.satrec = satellite.json2satrec(omm as unknown as satellite.OMMJsonObject);
  }

  /** Posición geodésica en un instante, o null si SGP4 no converge. */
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

  /** Traza entre dos instantes, muestreada cada `stepSeconds`. */
  track(from: Date, to: Date, stepSeconds = 30): GeoPosition[] {
    const points: GeoPosition[] = [];
    for (let t = from.getTime(); t <= to.getTime(); t += stepSeconds * 1000) {
      const p = this.positionAt(new Date(t));
      if (p) points.push(p);
    }
    return points;
  }

  /** Horas transcurridas desde la época: cuánto "estiramos" los elementos. */
  hoursSinceEpoch(now: Date): number {
    return (now.getTime() - this.epoch.getTime()) / 3_600_000;
  }
}
