/**
 * Definiciones: la capa semántica en pantalla.
 *
 * Cualquier elemento con data-def="esquema.tabla.columna" abre, al pulsarlo, la definición que dbt
 * escribió en el warehouse (servida por /api/dictionary). Se descarga una vez por tabla.
 * Uso: infoButton("gold_core.fct_orbit_observation.delta_a_m", "Δa") devuelve el botón (i).
 */
import { api, type ColumnDefinition } from "../api/client";
import { esc } from "../lib/html";

const cache = new Map<string, Promise<ColumnDefinition[]>>();
let popover: HTMLDivElement | null = null;

function dictionary(schema: string, table: string): Promise<ColumnDefinition[]> {
  const key = `${schema}.${table}`;
  if (!cache.has(key)) cache.set(key, api.dictionary(schema, table));
  return cache.get(key)!;
}

export function infoButton(ref: string, label: string): string {
  return `<button class="info" data-def="${esc(ref)}" aria-label="Definition of ${esc(label)}">i</button>`;
}

function close(): void {
  popover?.remove();
  popover = null;
}

async function open(button: HTMLElement): Promise<void> {
  close();
  const [schema, table, column] = (button.dataset.def ?? "").split(".");
  popover = document.createElement("div");
  popover.className = "def-popover";
  popover.setAttribute("role", "dialog");
  popover.innerHTML = `<p class="muted">Loading…</p>`;
  document.body.appendChild(popover);
  const r = button.getBoundingClientRect();
  popover.style.top = `${window.scrollY + r.bottom + 8}px`;
  popover.style.left = `${Math.min(window.scrollX + r.left, window.scrollX + window.innerWidth - 380)}px`;
  try {
    const def = (await dictionary(schema, table)).find((c) => c.column === column);
    if (!popover) return;
    popover.innerHTML = `
      <p class="def-name mono">${esc(column)} <span class="muted">${esc(def?.type ?? "")}</span></p>
      <p>${esc(def?.definition ?? "No definition yet.")}</p>
      ${def?.unit ? `<p>Unit: <span class="mono">${esc(def.unit)}</span></p>` : ""}
      <p class="muted mono">${esc(schema)}.${esc(table)}</p>`;
  } catch (e) {
    if (popover) popover.innerHTML = `<p class="error">${esc((e as Error).message)}</p>`;
  }
}

/** Activa los botones (i) de toda la página. Se llama una vez al arrancar. */
export function initDefinitions(): void {
  document.addEventListener("click", (e) => {
    const target = (e.target as HTMLElement).closest<HTMLElement>("[data-def]");
    if (target) { e.stopPropagation(); open(target); return; }
    if (popover && !popover.contains(e.target as Node)) close();
  });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") close(); });
}
