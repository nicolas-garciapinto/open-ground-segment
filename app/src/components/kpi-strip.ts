/** KpiStrip: row of key figures. Each one can carry its (i) definition button. */
import { esc } from "../lib/html";

export interface Kpi {
  label: string;
  value: string;
  note: string;
  tone?: "default" | "fresh" | "warn" | "stale";
  info?: string; // (i) button, already rendered
}

export function kpiStrip(items: Kpi[]): string {
  return `<section class="kpis" aria-label="Key figures">${items
    .map((k) => `
      <div class="panel kpi">
        <div class="kpi-head"><span class="muted small">${esc(k.label)}</span>${k.info ?? ""}</div>
        <span class="mono kpi-value tone-${k.tone ?? "default"}">${esc(k.value)}</span>
        <span class="muted small">${esc(k.note)}</span>
      </div>`)
    .join("")}</section>`;
}
