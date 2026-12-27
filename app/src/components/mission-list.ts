/**
 * MissionList: expandable list by mission, with one row per satellite.
 * API:
 *   render(missions)          draws the list (it remembers which missions are open)
 *   onSelect(callback)        called when a satellite is clicked (norad)
 */
import { esc } from "../lib/html";

export interface SatelliteRow {
  norad: number;
  name: string;
  altitudeKm: number;
  ageLabel: string;
  tone: "fresh" | "warn" | "stale";
  spark: string;          // SVG, already rendered
  lastJump: string;
  lastJumpHot: boolean;
}

export interface MissionGroup {
  name: string;
  sensor: string;
  color: string;
  satellites: SatelliteRow[];
}

const TONE_RANK = { fresh: 0, warn: 1, stale: 2 };

export class MissionList {
  private open = new Set<string>();
  private selectCallback: (norad: number) => void = () => {};
  private last: MissionGroup[] = [];

  constructor(private readonly container: HTMLElement, initiallyOpen: string[] = []) {
    initiallyOpen.forEach((m) => this.open.add(m));
    container.addEventListener("click", (e) => {
      const el = e.target as HTMLElement;
      const toggle = el.closest<HTMLElement>("[data-toggle]");
      if (toggle) {
        const m = toggle.dataset.toggle!;
        this.open.has(m) ? this.open.delete(m) : this.open.add(m);
        this.render(this.last);
        return;
      }
      if (el.closest("[data-expand-all]")) {
        const allOpen = this.last.every((m) => this.open.has(m.name));
        this.open = allOpen ? new Set() : new Set(this.last.map((m) => m.name));
        this.render(this.last);
        return;
      }
      const sat = el.closest<HTMLElement>("[data-norad]");
      if (sat) this.selectCallback(Number(sat.dataset.norad));
    });
  }

  onSelect(callback: (norad: number) => void): void {
    this.selectCallback = callback;
  }

  render(missions: MissionGroup[]): void {
    this.last = missions;
    const allOpen = missions.every((m) => this.open.has(m.name));
    this.container.innerHTML = `
      <div class="section-head"><h2 class="eyebrow">Missions</h2>
        <button class="link-button" data-expand-all>${allOpen ? "Collapse all" : "Expand all"}</button></div>
      ${missions.map((m) => this.mission(m)).join("")}`;
  }

  private mission(m: MissionGroup): string {
    const isOpen = this.open.has(m.name);
    const alts = m.satellites.map((s) => s.altitudeKm);
    const lo = Math.min(...alts).toFixed(0), hi = Math.max(...alts).toFixed(0);
    const worst = [...m.satellites].sort((a, b) => TONE_RANK[b.tone] - TONE_RANK[a.tone])[0];
    return `
      <div class="panel mission">
        <button class="mission-head" data-toggle="${esc(m.name)}" aria-expanded="${isOpen}">
          <span class="dot" style="background:${m.color}"></span>
          <span class="mission-title"><strong>${esc(m.name)}</strong>
            <span class="muted small">${esc(m.sensor)} · ${m.satellites.length} satellite${m.satellites.length > 1 ? "s" : ""}</span></span>
          <span class="mono muted small">${lo === hi ? lo : `${lo}–${hi}`} km</span>
          <span class="mono small tone-${worst.tone}">● ${esc(worst.ageLabel)}</span>
          <span class="muted" aria-hidden="true">${isOpen ? "▾" : "▸"}</span>
        </button>
        ${isOpen ? `<div class="mission-body">${m.satellites.map((s) => this.row(s)).join("")}</div>` : ""}
      </div>`;
  }

  private row(s: SatelliteRow): string {
    return `
      <button class="sat-row" data-norad="${s.norad}">
        <span class="sat-name"><strong>${esc(s.name)}</strong>
          <span class="mono small tone-${s.tone}">● ${esc(s.ageLabel)} since last epoch</span></span>
        <span class="mono">${s.altitudeKm.toFixed(2)} <span class="muted small">km</span></span>
        ${s.spark}
        <span class="small muted right">Last jump<br><span class="mono ${s.lastJumpHot ? "tone-warn" : ""}">${esc(s.lastJump)}</span></span>
      </button>`;
  }
}
