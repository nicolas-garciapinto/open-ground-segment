/**
 * Start-up and navigation. Two views, by address (hash):
 *   #/                    fleet
 *   #/satellite/<norad>   satellite
 * main.ts only sets up the common frame (header with the data freshness) and switches views.
 */
import "./style.css";
import { api } from "./api/client";
import { initDefinitions } from "./components/definitions";
import { mountFleetView } from "./views/fleet-view";
import { mountSatelliteView } from "./views/satellite-view";
import { fmtUtc, utc } from "./lib/time";
import { esc } from "./lib/html";

const app = document.getElementById("app")!;
app.innerHTML = `
  <header class="topbar">
    <a class="brand" href="#/"><svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#FFB547" stroke-width="1.6" aria-hidden="true"><circle cx="12" cy="12" r="4"/><ellipse cx="12" cy="12" rx="10" ry="4" transform="rotate(-30 12 12)"/></svg>open-ground-segment</a>
    <nav aria-label="Views"><a href="#/" data-nav="fleet">Fleet</a><a href="#/satellite" data-nav="satellite">Satellite</a></nav>
    <div class="spacer"></div>
    <div class="mono small muted status"><span id="as-of"></span><span id="clock"></span></div>
  </header>
  <main id="view"></main>`;

const view = document.getElementById("view")!;
let unmount: (() => void) | null = null;
let lastSatellite: number | null = null;
const navigate = (hash: string) => { location.hash = hash; };

async function route(): Promise<void> {
  unmount?.();
  unmount = null;
  const m = location.hash.match(/^#\/satellite(?:\/(\d+))?/);
  document.querySelectorAll<HTMLAnchorElement>("[data-nav]").forEach((a) =>
    a.classList.toggle("active", a.dataset.nav === (m ? "satellite" : "fleet")));
  try {
    if (m) {
      const norad = m[1] ? Number(m[1]) : lastSatellite;
      if (!norad) return navigate("#/");
      lastSatellite = norad;
      document.querySelector<HTMLAnchorElement>("[data-nav=satellite]")!.href = `#/satellite/${norad}`;
      unmount = await mountSatelliteView(view, norad, navigate);
    } else {
      unmount = await mountFleetView(view, navigate);
    }
  } catch (e) {
    view.innerHTML = `<p class="error pad">Could not load data. Is the API running?<br><code>${esc((e as Error).message)}</code></p>`;
  }
}

async function loadStatus(): Promise<void> {
  try {
    const s = await api.status();
    document.getElementById("as-of")!.textContent = `Data as of ${fmtUtc(utc(s.data_as_of_utc))} UTC`;
  } catch { /* the header can live without this */ }
}

setInterval(() => { document.getElementById("clock")!.textContent = `${fmtUtc(new Date(), true)} UTC`; }, 1000);
window.addEventListener("hashchange", route);
initDefinitions();
loadStatus();
route();
