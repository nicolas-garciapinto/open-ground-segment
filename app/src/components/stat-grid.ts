/** StatGrid: grid of values with their unit, for profiles (current orbit, data health). */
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
