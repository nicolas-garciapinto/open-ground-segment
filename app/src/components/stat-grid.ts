/** StatGrid: rejilla de valores con unidad, para fichas (órbita actual, salud del dato). */
import { esc } from "../lib/html";

export interface Stat {
  label: string;
  value: string;
  unit?: string;
  info?: string;
}

export function statGrid(items: Stat[]): string {
  return `<div class="stat-grid">${items
    .map((s) => `
      <div class="stat">
        <span class="muted small stat-head">${esc(s.label)}${s.info ?? ""}</span>
        <span class="mono stat-value">${esc(s.value)}${s.unit ? ` <span class="muted small">${esc(s.unit)}</span>` : ""}</span>
      </div>`)
    .join("")}</div>`;
}
