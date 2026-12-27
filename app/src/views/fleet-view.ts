/**
 * Vista de flota: cifras clave, globo con toda la flota y lista desplegable por misión.
 * Todo lo que depende de un umbral o de "ahora" se calcula aquí, al vuelo: el dato solo trae medidas.
 */
import { api, type Measurement } from "../api/client";
import { GlobeView, type Marker } from "../components/globe-view";
import { kpiStrip, type Kpi } from "../components/kpi-strip";
import { MissionList, type MissionGroup, type SatelliteRow } from "../components/mission-list";
import { sparkline } from "../components/sparkline";
import { infoButton } from "../components/definitions";
import { fleetData } from "../state/data";
import { settings, type Settings } from "../state/settings";
import { groupBy, median } from "../lib/stats";
import { fmtAge, fmtDay, hoursSince, utc } from "../lib/time";
import { fmtDeltaA } from "../lib/format";
import { missionColor } from "../lib/missions";
import { esc } from "../lib/html";

const HEADING_MS = 6 * 60_000; // trayectoria dibujada delante de cada satélite: sus próximos 6 minutos
const OM = "gold_core.fct_orbit_observation";
const FS = "gold_fleet_monitoring.fleet_status";

type Tone = "fresh" | "warn" | "stale";
/** One setting for both limits: a satellite is stale at twice the age that still counts as fresh. */
const staleHours = (s: Settings): number => 2 * s.freshHours;
const tone = (ageH: number, s: Settings): Tone => (ageH > staleHours(s) ? "stale" : ageH > s.freshHours ? "warn" : "fresh");

export async function mountFleetView(root: HTMLElement, navigate: (hash: string) => void): Promise<() => void> {
  root.innerHTML = `<p class="muted pad">Loading fleet…</p>`;
  const [{ fleet, orbits }, measurements] = await Promise.all([fleetData(), api.measurements(90)]);
  const byNorad = groupBy(measurements, (m) => m.norad_cat_id);

  root.innerHTML = `
    <div class="page">
      <div class="title-row">
        <div><h1>Fleet health</h1>
          <p class="muted">${fleet.length} Earth-observation satellites · orbits from Space-Track element sets</p></div>
        <div class="controls">
          <label>Fresh if newer than
            <select id="fresh">${[12, 24, 48, 72].map((h) => `<option value="${h}">${h} h</option>`).join("")}</select></label>
          <label>Jumps above
            <select id="jump">${[5, 10, 25, 50, 100, 1000].map((m) => `<option value="${m}">${fmtDeltaA(m).replace("+", "")}</option>`).join("")}</select></label>
        </div>
      </div>
      <div id="kpis"></div>
      <div class="split">
        <div class="split-main">
          <section class="panel screen" aria-label="Live view">
            <div class="screen-head"><span class="eyebrow mono">LIVE · ${orbits.size} SATELLITES · SGP4 IN BROWSER</span></div>
            <div class="globe-box" id="globe"></div>
            <div class="screen-foot muted small"><span>Drag to rotate · scroll to zoom · click a satellite to open it</span><span class="mono" id="prop"></span></div>
          </section>
          <section class="panel" aria-label="Above your thresholds"><h2 class="h2">Above your thresholds</h2><div id="alerts" class="alerts"></div></section>
        </div>
        <section class="split-side" id="missions" aria-label="Missions"></section>
      </div>
    </div>`;

  const freshSel = root.querySelector<HTMLSelectElement>("#fresh")!;
  const jumpSel = root.querySelector<HTMLSelectElement>("#jump")!;
  freshSel.value = String(settings.get().freshHours);
  jumpSel.value = String(settings.get().jumpMeters);
  freshSel.onchange = () => settings.set({ freshHours: Number(freshSel.value) });
  jumpSel.onchange = () => settings.set({ jumpMeters: Number(jumpSel.value) });

  const missionList = new MissionList(root.querySelector("#missions")!, [fleet[0]?.mission].filter(Boolean) as string[]);
  missionList.onSelect((norad) => navigate(`#/satellite/${norad}`));

  const lastJump = (rows: Measurement[], thr: number) =>
    [...rows].reverse().find((m) => m.delta_a_m !== null && Math.abs(m.delta_a_m) > thr);

  function renderData(): void {
    const s = settings.get(), now = new Date();
    const weekAgo = now.getTime() - 7 * 86_400_000;
    const ages = fleet.map((f) => hoursSince(f.last_epoch_utc, now));
    const recent = measurements.filter((m) => utc(m.epoch_utc).getTime() >= weekAgo);
    const jumps7d = recent.filter((m) => m.delta_a_m !== null && Math.abs(m.delta_a_m) > s.jumpMeters);
    const stale = fleet.filter((_, i) => ages[i] > staleHours(s));
    const name = (norad: number) => fleet.find((f) => f.norad_cat_id === norad)?.fleet_name ?? String(norad);

    const kpis: Kpi[] = [
      { label: "Satellites tracked", value: String(fleet.length), note: `${fleet.filter((f) => f.is_in_orbit).length} in orbit` },
      { label: "Fresh data", value: `${ages.filter((a) => a <= s.freshHours).length} / ${fleet.length}`, note: `newest element set < ${s.freshHours} h`, tone: "fresh", info: infoButton(`${FS}.last_epoch_utc`, "last epoch") },
      { label: `No data > ${staleHours(s)} h`, value: String(stale.length), note: stale.map((f) => f.fleet_name).join(", ") || "none", tone: stale.length ? "stale" : "default" },
      { label: "Median publication lag · 7 d", value: `${median(recent.map((m) => m.publication_lag_hours)).toFixed(1)} h`, note: "epoch → published", info: infoButton(`${OM}.publication_lag_hours`, "publication lag") },
      { label: `Jumps above ${fmtDeltaA(s.jumpMeters).replace("+", "")} · 7 d`, value: String(jumps7d.length), note: [...new Set(jumps7d.map((m) => name(m.norad_cat_id)))].join(", ") || "none", tone: jumps7d.length ? "warn" : "default", info: infoButton(`${OM}.delta_a_m`, "Δa") },
    ];
    root.querySelector("#kpis")!.innerHTML = kpiStrip(kpis);

    const alerts = [
      ...stale.map((f) => ({ norad: f.norad_cat_id, sat: f.fleet_name, text: `No new element set for ${fmtAge(hoursSince(f.last_epoch_utc, now))}`, tone: "stale" })),
      ...jumps7d.slice(-6).reverse().map((m) => ({ norad: m.norad_cat_id, sat: name(m.norad_cat_id), text: `Δa ${fmtDeltaA(m.delta_a_m!)} on ${fmtDay(utc(m.epoch_utc))} · Δv ≈ ${Math.abs(m.delta_v_equivalent_cm_s!).toFixed(2)} cm/s`, tone: "warn" })),
    ];
    root.querySelector("#alerts")!.innerHTML = alerts.length
      ? alerts.map((a) => `<button class="alert" data-norad="${a.norad}"><span class="dot tone-bg-${a.tone}"></span><span><strong>${esc(a.sat)}</strong><br><span class="muted small">${esc(a.text)}</span></span></button>`).join("")
      : `<p class="muted small">Nothing above your thresholds.</p>`;

    const groups: MissionGroup[] = [...groupBy(fleet, (f) => f.mission).entries()]
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([mission, sats]) => ({
        name: mission,
        sensor: sats[0].sensor,
        color: missionColor(mission),
        satellites: sats.map((f): SatelliteRow => {
          const rows = byNorad.get(f.norad_cat_id) ?? [];
          const last30 = rows.filter((m) => utc(m.epoch_utc).getTime() >= now.getTime() - 30 * 86_400_000);
          const j = lastJump(rows, s.jumpMeters);
          const age = hoursSince(f.last_epoch_utc, now);
          return {
            norad: f.norad_cat_id, name: f.fleet_name, altitudeKm: f.mean_altitude_km,
            ageLabel: fmtAge(age), tone: tone(age, s),
            spark: sparkline(last30.map((m) => m.mean_altitude_km), missionColor(mission), `${f.fleet_name} mean altitude, last 30 days`),
            lastJump: j ? `${fmtDeltaA(j.delta_a_m!)} · ${fmtDay(utc(j.epoch_utc))}` : "none in 90 d",
            lastJumpHot: !!j && utc(j.epoch_utc).getTime() >= weekAgo,
          };
        }),
      }));
    missionList.render(groups);
  }

  root.querySelector("#alerts")!.addEventListener("click", (e) => {
    const b = (e.target as HTMLElement).closest<HTMLElement>("[data-norad]");
    if (b) navigate(`#/satellite/${b.dataset.norad}`);
  });

  const globe = new GlobeView(root.querySelector("#globe")!, { altitude: 2.6 });
  globe.onSelect((id) => navigate(`#/satellite/${id}`));
  const tick = () => {
    const now = new Date();
    const markers: Marker[] = [];
    for (const [id, orbit] of orbits) {
      const p = orbit.positionAt(now);
      const heading = orbit.track(new Date(now.getTime() + 20_000), new Date(now.getTime() + HEADING_MS), 20);
      if (p) markers.push({ id, label: orbit.name, ...p, heading, color: missionColor(orbit.mission), selected: false });
    }
    globe.setMarkers(markers);
    root.querySelector("#prop")!.textContent = `${markers.length} / ${orbits.size} propagated`;
  };

  renderData();
  tick();
  const timer = window.setInterval(tick, 1000);
  const unsubscribe = settings.subscribe(renderData);
  return () => { window.clearInterval(timer); unsubscribe(); globe.destroy(); };
}
