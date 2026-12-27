/**
 * Settings of the viewer: freshness and jump thresholds, and the time range.
 * They are not rules of the data: they only change what is highlighted. Remembered in this browser if possible.
 */
export interface Settings {
  freshHours: number;   // data is "fresh" if the last epoch is newer than this; stale at twice this age
  jumpMeters: number;   // highlight |Δa| above this
  rangeDays: number;    // window of the satellite view
}

const KEY = "ogs.settings.v1";
const DEFAULTS: Settings = { freshHours: 24, jumpMeters: 10, rangeDays: 90 };
const listeners = new Set<(s: Settings) => void>();

function load(): Settings {
  try {
    const raw = localStorage.getItem(KEY);
    return raw ? { ...DEFAULTS, ...JSON.parse(raw) } : { ...DEFAULTS };
  } catch {
    return { ...DEFAULTS };
  }
}

let current = load();

export const settings = {
  get: (): Settings => current,
  set(patch: Partial<Settings>): void {
    current = { ...current, ...patch };
    try { localStorage.setItem(KEY, JSON.stringify(current)); } catch { /* no storage: memory only */ }
    listeners.forEach((l) => l(current));
  },
  subscribe(listener: (s: Settings) => void): () => void {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },
};
