import { esc } from "../lib/html";

/** Sparkline: una línea mínima, sin ejes. Devuelve SVG como texto. */
export function sparkline(values: number[], color: string, label: string): string {
  if (values.length < 2) return `<svg class="spark" role="img" aria-label="${esc(label)}: not enough data"></svg>`;
  const min = Math.min(...values), max = Math.max(...values), span = max - min || 1;
  const pts = values.map((v, i) => `${((i / (values.length - 1)) * 120).toFixed(1)},${(29 - ((v - min) / span) * 26).toFixed(1)}`);
  return `<svg class="spark" viewBox="0 0 120 32" preserveAspectRatio="none" role="img" aria-label="${esc(label)}">
    <polyline points="${pts.join(" ")}" fill="none" stroke="${color}" stroke-width="1.5" vector-effect="non-scaling-stroke"/></svg>`;
}
