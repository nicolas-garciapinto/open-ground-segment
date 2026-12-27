/**
 * Vista de satélite: ficha, altura media con saltos resaltados, globo con su traza de hoy,
 * órbita actual, salud del dato y mayores cambios entre juegos de elementos.
 */
import { api, type Measurement } from "../api/client";
import { GlobeView } from "../components/globe-view";
import { TimeSeriesChart, type SeriesPoint } from "../components/timeseries-chart";
import { statGrid } from "../components/stat-grid";
import { dataTable } from "../components/data-table";
import { infoButton } from "../components/definitions";
import { fleetData } from "../state/data";
import { settings } from "../state/settings";
import { max, median } from "../lib/stats";
import { fmtAge, fmtUtc, hoursSince, utc } from "../lib/time";
import { fmtDeltaA, fmtSigned } from "../lib/format";
import { missionColor } from "../lib/missions";
import { esc } from "../lib/html";

const RANGES = [7, 30, 90, 365];
const GROUND_ALT_KM = 5;
const OM = "gold_core.fct_orbit_observation";
const FS = "gold_fleet_monitoring.fleet_status";

export async function mountSatelliteView(root: HTMLElement, norad: number, navigate: (hash: string) => void): Promise<() => void> {
  root.innerHTML = `<p class="muted pad">Loading satellite…</p>`;
  const { fleet, orbits } = await fleetData();
  const sat = fleet.find((f) => f.norad_cat_id === norad);
  const orbit = orbits.get(norad);
  if (!sat || !orbit) {
    root.innerHTML = `<p class="pad">Satellite ${norad} is not in the fleet. <a href="#/">Back to the fleet</a></p>`;
    return () => {};
  }
  const color = missionColor(sat.mission);
  const launched = sat.launch_date ? `launched ${sat.launch_date} · ${((Date.now() - utc(sat.launch_date).getTime()) / 3.156e10).toFixed(1)} y` : "launch date unknown";

  root.innerHTML = `
    <div class="page">
      <div class="title-row">
        <div class="stack">
          <a href="#/" class="small">← Fleet</a>
          <div class="row">
            <h1>${esc(sat.fleet_name)}</h1>
            <label class="sr-only" for="sat">Satellite</label>
            <select id="sat">${[...fleet].sort((a, b) => a.fleet_name.localeCompare(b.fleet_name))
              .map((f) => `<option value="${f.norad_cat_id}" ${f.norad_cat_id === norad ? "selected" : ""}>${esc(f.fleet_name)}</option>`).join("")}</select>
          </div>
          <div class="chips">
            <span class="chip" style="color:${color}">${esc(sat.mission)}${sat.program !== sat.mission ? ` · ${esc(sat.program)}` : ""}</span>
            <span class="chip">${esc(sat.sensor)}</span>
            <span class="chip mono">NORAD ${sat.norad_cat_id}</span>
            <span class="chip mono">${esc(launched)}</span>
          </div>
        </div>
        <div class="pills" role="group" aria-label="Time range">
          ${RANGES.map((d) => `<button class="mono" data-range="${d}">${d === 365 ? "1 y" : `${d} d`}</button>`).join("")}
        </div>
      </div>

      <div class="split">
        <section class="panel split-main" aria-label="Mean altitude">
          <div class="panel-head">
            <div class="row"><h2 class="h2">Mean altitude</h2>${infoButton(`${OM}.mean_altitude_km`, "mean altitude")}<span class="mono muted small" id="count"></span></div>
            <label class="small muted row">Highlight jumps above
              <input id="thr" type="range" min="1" max="200" step="1">
              <span class="mono tone-warn" id="thr-val"></span>${infoButton(`${OM}.delta_a_m`, "Δa")}</label>
          </div>
          <div id="chart"></div>
          <p class="muted small">Hover the line for Δa, Δv equivalent and Δt since the previous element set. Highlighting is a view setting: the data stores measurements only.</p>
        </section>
        <section class="panel screen split-side-narrow" aria-label="Live view">
          <div class="screen-head"><span class="eyebrow mono">LIVE · TODAY'S GROUND TRACK</span><span class="mono small" style="color:${color}">● now</span></div>
          <div class="globe-box small-globe" id="globe"></div>
          <dl class="mono small facts" id="now"></dl>
        </section>
      </div>

      <div class="split">
        <section class="panel half" aria-label="Current orbit">
          <h2 class="h2">Current orbit <span class="mono muted small">epoch ${fmtUtc(utc(sat.last_epoch_utc))} UTC</span></h2>
          ${statGrid([
            { label: "Mean altitude", value: sat.mean_altitude_km.toFixed(2), unit: "km", info: infoButton(`${FS}.mean_altitude_km`, "mean altitude") },
            { label: "Perigee", value: sat.perigee_altitude_km.toFixed(1), unit: "km", info: infoButton(`${FS}.perigee_altitude_km`, "perigee") },
            { label: "Apogee", value: sat.apogee_altitude_km.toFixed(1), unit: "km", info: infoButton(`${FS}.apogee_altitude_km`, "apogee") },
            { label: "Inclination", value: sat.inclination_deg.toFixed(3), unit: "°", info: infoButton(`${FS}.inclination_deg`, "inclination") },
            { label: "Period", value: sat.period_min.toFixed(2), unit: "min", info: infoButton(`${FS}.period_min`, "period") },
            { label: "BSTAR", value: sat.bstar.toExponential(1), unit: "1/R⊕", info: infoButton(`${FS}.bstar`, "BSTAR") },
          ])}
        </section>
        <section class="panel half" aria-label="Data health">
          <h2 class="h2">Data health <span class="mono muted small">in the selected range</span></h2>
          <div id="health"></div>
        </section>
      </div>

      <section class="panel" aria-label="Largest changes between element sets">
        <h2 class="h2">Largest changes between element sets <span class="mono muted small">sorted by |Δa|</span></h2>
        <div id="table"></div>
      </section>
    </div>`;

  root.querySelector<HTMLSelectElement>("#sat")!.onchange = (e) => navigate(`#/satellite/${(e.target as HTMLSelectElement).value}`);
  const chart = new TimeSeriesChart<Measurement>(root.querySelector("#chart")!, `${sat.fleet_name} mean altitude over time`);
  const thr = root.querySelector<HTMLInputElement>("#thr")!;
  thr.value = String(settings.get().jumpMeters);
  thr.oninput = () => settings.set({ jumpMeters: Number(thr.value) });
  root.querySelectorAll<HTMLButtonElement>("[data-range]").forEach((b) => (b.onclick = () => settings.set({ rangeDays: Number(b.dataset.range) })));

  let rows: Measurement[] = [];
  let loadedDays = -1;

  async function load(): Promise<void> {
    const days = settings.get().rangeDays;
    if (days === loadedDays) return render();
    loadedDays = days;
    rows = await api.measurements(days, norad);
    render();
  }

  function render(): void {
    const s = settings.get(), now = new Date();
    root.querySelectorAll<HTMLButtonElement>("[data-range]").forEach((b) => b.classList.toggle("active", Number(b.dataset.range) === s.rangeDays));
    root.querySelector("#thr-val")!.textContent = `${s.jumpMeters} m`;
    root.querySelector("#count")!.textContent = `${rows.length} element sets · last ${s.rangeDays} days`;

    const isJump = (m: Measurement) => m.delta_a_m !== null && Math.abs(m.delta_a_m) > s.jumpMeters;
    const points: SeriesPoint<Measurement>[] = rows.map((m) => ({ t: utc(m.epoch_utc), y: m.mean_altitude_km, meta: m }));
    const last = rows.length ? utc(rows[rows.length - 1].epoch_utc) : now;
    chart.setData({
      points, color, decimals: 3,
      from: new Date(last.getTime() - s.rangeDays * 86_400_000), to: last,
      highlight: (p) => isJump(p.meta),
      tooltip: (p) => [
        `${fmtUtc(p.t)} UTC`,
        `${p.y.toFixed(3)} km`,
        p.meta.delta_a_m === null ? "first in range" : `Δa ${fmtSigned(p.meta.delta_a_m, 1)} m`,
        p.meta.delta_v_equivalent_cm_s === null ? "" : `Δv ≈ ${fmtSigned(p.meta.delta_v_equivalent_cm_s, 2)} cm/s`,
        p.meta.delta_t_hours === null ? "" : `Δt ${p.meta.delta_t_hours.toFixed(1)} h`,
      ].filter(Boolean),
    });

    root.querySelector("#health")!.innerHTML = statGrid([
      { label: "Element sets", value: String(rows.length) },
      { label: "Newest epoch", value: fmtAge(hoursSince(sat!.last_epoch_utc, now)), unit: "ago", info: infoButton(`${FS}.last_epoch_utc`, "last epoch") },
      { label: "Last publication", value: fmtAge(hoursSince(sat!.last_published_at_utc, now)), unit: "ago", info: infoButton(`${FS}.last_published_at_utc`, "last publication") },
      { label: "Median publication lag", value: median(rows.map((m) => m.publication_lag_hours)).toFixed(1), unit: "h", info: infoButton(`${OM}.publication_lag_hours`, "publication lag") },
      { label: "Longest gap", value: max(rows.map((m) => m.delta_t_hours ?? 0)).toFixed(1), unit: "h", info: infoButton(`${OM}.delta_t_hours`, "Δt") },
      { label: "Jumps above threshold", value: String(rows.filter(isJump).length) },
    ]);

    const top = rows.filter((m) => m.delta_a_m !== null).sort((a, b) => Math.abs(b.delta_a_m!) - Math.abs(a.delta_a_m!)).slice(0, 5);
    root.querySelector("#table")!.innerHTML = dataTable<Measurement>([
      { header: "Epoch (UTC)", cell: (m) => fmtUtc(utc(m.epoch_utc)) },
      { header: "Δt (h)", numeric: true, cell: (m) => m.delta_t_hours!.toFixed(1) },
      { header: "Δa", numeric: true, cell: (m) => fmtDeltaA(m.delta_a_m!), tone: (m) => (isJump(m) ? "tone-warn" : null) },
      { header: "Δa rate (m/day)", numeric: true, cell: (m) => fmtSigned(m.delta_a_rate_m_per_day!, 1) },
      { header: "Δv equiv. (cm/s)", numeric: true, cell: (m) => fmtSigned(m.delta_v_equivalent_cm_s!, 2) },
    ], top, "No changes in this range");
  }

  // Globo: solo este satélite, su traza de hoy sobre el suelo y su vuelta actual
  const globe = new GlobeView(root.querySelector("#globe")!, { altitude: 2.2 });
  const dayStart = new Date(); dayStart.setUTCHours(0, 0, 0, 0);
  const ground = orbit.track(dayStart, new Date(dayStart.getTime() + 86_400_000), 30).map((p) => ({ ...p, altKm: GROUND_ALT_KM }));
  const half = (sat.period_min / 2) * 60_000;
  const tick = () => {
    const now = new Date();
    const p = orbit.positionAt(now);
    globe.setPaths([
      { kind: "ground", points: ground },
      // la vuelta actual, con el instante "ahora" incluido exactamente: así el punto cae sobre la línea
      { kind: "orbit", points: [...orbit.track(new Date(now.getTime() - half), now, 30), ...orbit.track(now, new Date(now.getTime() + half), 30)] },
    ]);
    const heading = orbit.track(new Date(now.getTime() + 20_000), new Date(now.getTime() + 6 * 60_000), 20);
    if (p) globe.setMarkers([{ id: norad, label: sat.fleet_name, ...p, heading, color, selected: true }]);
    root.querySelector("#now")!.innerHTML = p
      ? `<dt>Now over</dt><dd>${Math.abs(p.lat).toFixed(2)}° ${p.lat >= 0 ? "N" : "S"}, ${Math.abs(p.lng).toFixed(2)}° ${p.lng >= 0 ? "E" : "W"}</dd>
         <dt>Height</dt><dd>${p.altKm.toFixed(0)} km</dd><dt>Elements age</dt><dd>${orbit.hoursSinceEpoch(now).toFixed(1)} h</dd>`
      : `<dt>Position</dt><dd>propagation failed</dd>`;
  };
  tick();
  const here = orbit.positionAt(new Date());
  if (here) globe.focus(here.lat, here.lng, 2.2);

  await load();
  const timer = window.setInterval(tick, 2000);
  const unsubscribe = settings.subscribe(() => { load(); });
  return () => { window.clearInterval(timer); unsubscribe(); globe.destroy(); };
}
