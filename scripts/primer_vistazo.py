"""
Primer vistazo: cuándo pasa Sentinel-2 sobre La Línea de la Concepción
en los próximos 7 días, y cuáles de esas pasadas te dejan dentro de su franja de imagen.

Ejecutar desde la raíz del repositorio:
    uv run python scripts/primer_vistazo.py
"""
import requests
from skyfield.api import EarthSatellite, load, wgs84

# 1. Elementos orbitales actuales de los Sentinel-2, en formato OMM (JSON), desde CelesTrak.
URL = "https://celestrak.org/NORAD/elements/gp.php?NAME=SENTINEL-2&FORMAT=json"

# 2. El punto en tierra (La Línea de la Concepción, aproximado).
LUGAR = wgs84.latlon(36.17, -5.35)
NOMBRE_LUGAR = "La Línea de la Concepción"

# 3. Sentinel-2 vuela a unos 786 km y su franja de imagen mide 290 km.
#    En el borde de la franja (145 km de la traza) la elevación exacta es ~78,3°
#    (ver notebooks/01_geometria_observador_satelite.ipynb).
#    Si al pasar el satélite lo ves por encima de 78°, tu punto queda dentro de la franja.
ELEVACION_MINIMA = 78.0
DIAS = 7


def descargar_omm(url: str) -> list[dict]:
    respuesta = requests.get(url, timeout=30)
    respuesta.raise_for_status()
    return respuesta.json()


def main() -> None:
    ts = load.timescale()
    registros = descargar_omm(URL)
    print(f"Satélites recibidos: {[r['OBJECT_NAME'] for r in registros]}\n")

    t0 = ts.now()
    t1 = ts.tt_jd(t0.tt + DIAS)

    for omm in registros:
        sat = EarthSatellite.from_omm(ts, omm)
        print(f"== {sat.name} (época de los elementos: {sat.epoch.utc_strftime('%Y-%m-%d %H:%M')} UTC)")
        tiempos, eventos = sat.find_events(LUGAR, t0, t1, altitude_degrees=ELEVACION_MINIMA)
        pasadas = [t for t, e in zip(tiempos, eventos) if e == 1]  # 1 = punto más alto de la pasada
        if not pasadas:
            print(f"   Ninguna pasada sobre {NOMBRE_LUGAR} por encima de {ELEVACION_MINIMA:.0f}° en {DIAS} días.\n")
            continue
        for t in pasadas:
            elevacion, _, distancia = (sat - LUGAR).at(t).altaz()
            print(f"   {t.utc_strftime('%Y-%m-%d %H:%M')} UTC · elevación {elevacion.degrees:5.1f}° · distancia {distancia.km:6.0f} km")
        print()


if __name__ == "__main__":
    main()
