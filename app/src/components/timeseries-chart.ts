/**
 * TimeSeriesChart: SVG time series with information on hover and highlighted points.
 *
 * Generic: it knows nothing about orbits. It receives points {t, y}, which ones to highlight and what to say of each.
 * API:
 *   setData({ points, highlight, tooltip, color, decimals, from, to })
 */
import { esc } from "../lib/html";
import { fmtDay } from "../lib/time";

export interface SeriesPoint<M> {
  t: Date;
  y: number;
  meta: M;
}

export interface ChartData<M> {
  points: SeriesPoint<M>[];
  highlight: (p: SeriesPoint<M>) => boolean;
  tooltip: (p: SeriesPoint<M>) => string[];
  color: string;
  decimals: number;
  from: Date;
  to: Date;
}

const W = 860, H = 300, L = 70, R = 12, T = 14, B = 34;

export class TimeSeriesChart<M> {
  private data: ChartData<M> | null = null;
  private readonly tip: HTMLDivElement;

  constructor(private readonly container: HTMLElement, private readonly label: string) {
    container.classList.add("chart");
    this.tip = document.createElement("div");
    this.tip.className = "chart-tip mono";
    this.tip.hidden = true;
  }

  setData(data: ChartData<M>): void {
    this.data = data;
    this.render();
  }

  private render(): void {
    const d = this.data!;
    if (d.points.length < 2) {
      this.container.innerHTML = `<p class="muted">Not enough data in this range.</p>`;
      return;
    }
    const ys = d.points.map((p) => p.y);
    let lo = Math.min(...ys), hi = Math.max(...ys);
    const pad = (hi - lo) * 0.08 || 0.001;
    lo -= pad; hi += pad;
    const t0 = d.from.getTime(), t1 = d.to.getTime();
    const x = (t: Date) => L + ((t.getTime() - t0) / (t1 - t0)) * (W - L - R);
    const y = (v: number) => T + (1 - (v - lo) / (hi - lo)) * (H - T - B);

    const yTicks = [0, 1, 2, 3, 4].map((k) => lo + ((hi - lo) * k) / 4);
    const xTicks = [0, 1, 2, 3, 4].map((k) => new Date(t0 + ((t1 - t0) * k) / 4));
    const line = d.points.map((p) => `${x(p.t).toFixed(1)},${y(p.y).toFixed(1)}`).join(" ");
    const marks = d.points.filter(d.highlight);

    this.container.innerHTML = `
      <svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(this.label)}">
        ${yTicks.map((v) => `<line x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}" class="grid"/>
          <text x="${L - 8}" y="${y(v) + 4}" text-anchor="end" class="axis">${v.toFixed(d.decimals)}</text>`).join("")}
        ${xTicks.map((t, i) => `<text x="${x(t)}" y="${H - 10}" text-anchor="${i === 0 ? "start" : i === 4 ? "end" : "middle"}" class="axis">${fmtDay(t)}</text>`).join("")}
        <polyline points="${line}" fill="none" stroke="${d.color}" stroke-width="1.6"/>
        ${marks.map((p) => `<line x1="${x(p.t)}" x2="${x(p.t)}" y1="${T}" y2="${H - B}" class="mark-line"/>
          <circle cx="${x(p.t)}" cy="${y(p.y)}" r="5" class="mark"/>`).join("")}
        <circle class="cursor" r="5" cx="-10" cy="-10" fill="${d.color}"/>
        <rect class="hit" x="${L}" y="${T}" width="${W - L - R}" height="${H - T - B}" fill="transparent"/>
      </svg>`;
    this.container.appendChild(this.tip);

    const svg = this.container.querySelector("svg")!;
    const cursor = svg.querySelector<SVGCircleElement>(".cursor")!;
    const hit = svg.querySelector<SVGRectElement>(".hit")!;
    hit.addEventListener("mousemove", (e) => {
      const box = svg.getBoundingClientRect();
      const sx = ((e.clientX - box.left) / box.width) * W;
      const target = t0 + ((sx - L) / (W - L - R)) * (t1 - t0);
      let best = d.points[0];
      for (const p of d.points) if (Math.abs(p.t.getTime() - target) < Math.abs(best.t.getTime() - target)) best = p;
      cursor.setAttribute("cx", String(x(best.t)));
      cursor.setAttribute("cy", String(y(best.y)));
      this.tip.innerHTML = d.tooltip(best).map((l) => `<div>${esc(l)}</div>`).join("");
      this.tip.hidden = false;
      const px = (x(best.t) / W) * box.width, py = (y(best.y) / H) * box.height;
      this.tip.style.left = `${px + (px > box.width * 0.7 ? -220 : 14)}px`;
      this.tip.style.top = `${Math.max(0, py - 40)}px`;
    });
    hit.addEventListener("mouseleave", () => {
      this.tip.hidden = true;
      cursor.setAttribute("cx", "-10");
    });
  }
}
