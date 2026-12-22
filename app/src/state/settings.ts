/**
 * Ajustes de quien mira: umbrales de frescura y de salto, y el rango de tiempo.
 * No son reglas del dato: solo cambian cómo se resalta. Se recuerdan en este navegador si se puede.
 */
export interface Settings {
  freshHours: number;   // dato "fresco" si la última época es más reciente que esto
  jumpMeters: number;   // resaltar |Δa| por encima de esto
  rangeDays: number;    // ventana de la vista de satélite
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
    try { localStorage.setItem(KEY, JSON.stringify(current)); } catch { /* sin almacenamiento: solo en memoria */ }
    listeners.forEach((l) => l(current));
  },
  subscribe(listener: (s: Settings) => void): () => void {
    listeners.add(listener);
    return () => listeners.delete(listener);
  },
};
