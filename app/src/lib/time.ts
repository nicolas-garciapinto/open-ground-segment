/** Utilidades de tiempo. La API devuelve instantes UTC sin zona ("2026-12-22T06:14:00"): aquí se hacen explícitos. */

export const utc = (s: string): Date => new Date(s.endsWith("Z") ? s : s + "Z");

export const hoursSince = (s: string, now = new Date()): number => (now.getTime() - utc(s).getTime()) / 3_600_000;

export const fmtUtc = (d: Date, withSeconds = false): string =>
  d.toISOString().slice(0, withSeconds ? 19 : 16).replace("T", " ");

export const fmtDay = (d: Date): string =>
  d.toLocaleDateString("en-GB", { day: "numeric", month: "short", timeZone: "UTC" });

export const fmtAge = (hours: number): string =>
  hours < 48 ? `${hours.toFixed(0)} h` : `${(hours / 24).toFixed(1)} d`;
