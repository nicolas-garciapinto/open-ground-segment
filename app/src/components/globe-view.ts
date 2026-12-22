/**
 * GlobeView: globo 3D con satélites y trazas (globe.gl, basado en three.js).
 *
 * Componente sin conocimiento del dominio de datos: recibe marcadores y trazas ya calculados.
 * API:
 *   setMarkers(markers)   pinta los satélites a su altura real (a escala). Si un marcador trae
 *                         `heading` (sus próximas posiciones), dibuja delante una línea punteada
 *                         que sigue la curvatura de la órbita y una punta de flecha al final.
 *   setPaths(paths)       dibuja trazas: sobre el suelo (ground) o a la altura del satélite (orbit).
 *   onSelect(callback)    avisa cuando se hace clic en un satélite.
 *   focus(lat, lng)       gira la cámara hacia un punto.
 *   destroy()             libera el contexto WebGL (llamar al salir de la vista).
 */
import Globe from "globe.gl";

const EARTH_RADIUS_KM = 6371;

export interface TrackPoint {
  lat: number;
  lng: number;
  altKm: number;
}

export interface Marker extends TrackPoint {
  id: number;
  label: string;
  color: string;
  selected: boolean;
  dimmed?: boolean;
  /** Próximas posiciones, de ahora en adelante: la trayectoria que se dibuja delante del satélite. */
  heading?: TrackPoint[];
}

/** ground: proyectada sobre la superficie (lo que el satélite sobrevuela). orbit: a su altura real. */
export interface Path {
  kind: "ground" | "orbit";
  points: TrackPoint[];
}

interface DrawnPath {
  kind: "ground" | "orbit" | "heading";
  points: TrackPoint[];
  color?: string;
}

/** Elementos HTML del globo: el satélite (punto + nombre) o la punta de flecha de su trayectoria. */
type HtmlItem =
  | ({ kind: "satellite" } & Marker)
  | { kind: "tip"; id: number; lat: number; lng: number; altKm: number; from: TrackPoint; color: string; selected: boolean };

const PATH_STYLE = {
  ground: { stroke: 0.6, dash: 1, gap: 0, animateMs: 0 },
  // la vuelta actual, con trazos que avanzan en el sentido de la marcha (los puntos van en orden de tiempo)
  orbit: { stroke: 1.2, dash: 0.02, gap: 0.008, animateMs: 60000 },
  // la trayectoria inmediata: fina y punteada, en el color de la misión
  heading: { stroke: 0.5, dash: 0.08, gap: 0.06, animateMs: 2500 },
};
const PATH_COLOR = { ground: "rgba(255, 200, 80, 0.55)", orbit: "rgba(255, 255, 255, 0.85)" };

const alt = (p: TrackPoint) => p.altKm / EARTH_RADIUS_KM;

export class GlobeView {
  private readonly globe: InstanceType<typeof Globe>;
  private readonly observer: ResizeObserver;
  private selectCallback: (id: number) => void = () => {};
  private userPaths: Path[] = [];
  private headingPaths: DrawnPath[] = [];
  private readonly tips = new Map<number, { el: HTMLElement; item: Extract<HtmlItem, { kind: "tip" }> }>();
  private frame = 0;

  constructor(private readonly container: HTMLElement, options: { altitude?: number } = {}) {
    this.globe = new Globe(container)
      .globeImageUrl("/textures/earth-blue-marble.jpg")
      .bumpImageUrl("/textures/earth-topology.png")
      .backgroundImageUrl("/textures/night-sky.png")
      .showAtmosphere(true)
      .htmlElementsData([])
      .htmlLat((d: object) => (d as HtmlItem).lat)
      .htmlLng((d: object) => (d as HtmlItem).lng)
      .htmlAltitude((d: object) => alt(d as HtmlItem))
      .htmlElement((d: object) => this.renderItem(d as HtmlItem))
      .htmlTransitionDuration(0)
      .pathsData([])
      .pathPoints((d: object) => (d as DrawnPath).points)
      .pathPointLat((p: object) => (p as TrackPoint).lat)
      .pathPointLng((p: object) => (p as TrackPoint).lng)
      .pathPointAlt((p: object) => alt(p as TrackPoint))
      .pathColor((d: object) => { const p = d as DrawnPath; return p.kind === "heading" ? p.color! : PATH_COLOR[p.kind]; })
      .pathStroke((d: object) => PATH_STYLE[(d as DrawnPath).kind].stroke)
      .pathDashLength((d: object) => PATH_STYLE[(d as DrawnPath).kind].dash)
      .pathDashGap((d: object) => PATH_STYLE[(d as DrawnPath).kind].gap)
      .pathDashAnimateTime((d: object) => PATH_STYLE[(d as DrawnPath).kind].animateMs)
      .pathTransitionDuration(0);
    this.globe.pointOfView({ lat: 25, lng: -5, altitude: options.altitude ?? 2.4 });

    this.observer = new ResizeObserver(() =>
      this.globe.width(container.clientWidth).height(container.clientHeight));
    this.observer.observe(container);

    // Las puntas de flecha se reorientan en cada fotograma: al girar o hacer zoom cambia su
    // proyección en pantalla. Son pocas (≤ 16), así que el coste es despreciable.
    const loop = () => { this.orientTips(); this.frame = requestAnimationFrame(loop); };
    this.frame = requestAnimationFrame(loop);
  }

  setMarkers(markers: Marker[]): void {
    const items: HtmlItem[] = [];
    this.headingPaths = [];
    for (const m of markers) {
      items.push({ ...m, kind: "satellite" });
      const h = m.heading;
      if (h && h.length >= 2) {
        this.headingPaths.push({ kind: "heading", points: [m, ...h], color: m.color });
        items.push({ kind: "tip", id: m.id, ...h[h.length - 1], from: h[h.length - 2], color: m.color, selected: m.selected });
      }
    }
    this.tips.clear();
    this.globe.htmlElementsData(items);
    this.redrawPaths();
  }

  setPaths(paths: Path[]): void {
    this.userPaths = paths;
    this.redrawPaths();
  }

  onSelect(callback: (id: number) => void): void {
    this.selectCallback = callback;
  }

  focus(lat: number, lng: number, altitude = 2.2): void {
    this.globe.pointOfView({ lat, lng, altitude }, 1000);
  }

  destroy(): void {
    cancelAnimationFrame(this.frame);
    this.observer.disconnect();
    this.globe._destructor();
    this.container.innerHTML = "";
  }

  private redrawPaths(): void {
    this.globe.pathsData([...this.userPaths, ...this.headingPaths].filter((p) => p.points.length > 1));
  }

  /**
   * Cada punta apunta en pantalla desde el penúltimo punto de la trayectoria hacia el último,
   * proyectando los dos puntos 3D con la cámara actual.
   */
  private orientTips(): void {
    for (const { el, item } of this.tips.values()) {
      const a = this.globe.getScreenCoords(item.from.lat, item.from.lng, alt(item.from));
      const b = this.globe.getScreenCoords(item.lat, item.lng, alt(item));
      const deg = (Math.atan2(b.y - a.y, b.x - a.x) * 180) / Math.PI;
      el.style.transform = `translate(-50%, -50%) rotate(${deg}deg)`;
    }
  }

  private renderItem(d: HtmlItem): HTMLElement {
    return d.kind === "tip" ? this.renderTip(d) : this.renderSatellite(d);
  }

  /**
   * El elemento mide 0×0 y globe.gl lo centra en la posición del satélite: así el punto cae
   * exactamente sobre la órbita. El nombre va encima, separado, y no desplaza el punto.
   */
  private renderSatellite(m: Marker): HTMLElement {
    const el = document.createElement("button");
    el.className = "sat-marker" + (m.selected ? " selected" : "") + (m.dimmed ? " dimmed" : "");
    el.style.setProperty("--color", m.color);
    el.setAttribute("aria-label", m.label);
    el.innerHTML = `<span class="label">${m.label}</span><span class="dot"></span>`;
    el.style.pointerEvents = "auto";
    el.onclick = () => this.selectCallback(m.id);
    return el;
  }

  private renderTip(t: Extract<HtmlItem, { kind: "tip" }>): HTMLElement {
    const el = document.createElement("span");
    el.className = "sat-tip" + (t.selected ? " selected" : "");
    el.style.setProperty("--color", t.color);
    el.innerHTML = `<svg viewBox="0 0 12 12" aria-hidden="true"><path d="M3 2.5 L9 6 L3 9.5"/></svg>`;
    this.tips.set(t.id, { el: el.querySelector("svg") as unknown as HTMLElement, item: t });
    return el;
  }
}
