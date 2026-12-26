# 01 · Fichas de misión

> Fase B del roadmap. Qué se espera de cada misión por diseño, para compararlo después con lo que medimos.
> Regla: cada dato con su fuente. Lo que no está confirmado va marcado **[verificar]**.
> Última revisión: 2026-12-22.

## Resumen

| Misión | Satélites (lanzamiento) | Órbita nominal | Hora de paso | Repetición | Vida de diseño | Combustible | Operador |
|---|---|---|---|---|---|---|---|
| Sentinel-1 | 1A (2014-04-03), 1B (2016-04-25), 1C (2024-12-05), 1D (2025-11) | ~693 km, heliosíncrona, crepúsculo | 18:00 nodo ascendente | 12 días (6 con dos satélites) | 7,25 años, consumibles para 12 | 130 kg de hidracina **[verificar: otra fuente da masa seca 2146 kg sobre 2300]** | ESA/ESOC |
| Sentinel-2 | 2A (2015-06-23), 2B (2017-03-07), 2C (2024) | 786 km | 10:30 nodo descendente | 10 días (5 con dos) | 7,25 años, consumibles para 12 | 123 kg (incluye la retirada) | ESA/ESOC |
| Sentinel-3 | 3A (2016), 3B (2018), 3C (2026-09-15) | 814,5 km "de referencia", 98,65°, excentricidad congelada | 10:00 nodo descendente | 27 días | **[verificar]** | **[verificar]** | ESA + EUMETSAT |
| Sentinel-5P | 5P (2017-10-13) | 824 km | 13:30 nodo ascendente | 16 días | mínimo 7 años, consumibles para 10 | 82 kg | ESA/ESOC |
| Sentinel-6 | 6A Michael Freilich (2020-11-21), 6B (2025-11-17) | 1.336 km, 66°, **no heliosíncrona** | deriva | 10 días | mínimo 5,5 años (+2 de extensión) | 230 kg | ESA/EUMETSAT/NASA/NOAA |
| Landsat | 8 (2013-02-11), 9 (2021-09-27) | 705 km, 98,2° | ~10:00–10:12 nodo descendente | 16 días (8 con los dos) | 5 años, consumibles para 10 | **[verificar]** | USGS/NASA |
| PAZ | PAZ (2018-02-22) | 514 km, 97,44°, crepúsculo | 18:00 nodo ascendente | 11 días | 5,5 años | **[verificar]** | Hisdesat |

## Por misión: lo que importa para el catálogo

### Sentinel-1 (radar, interferometría)
- **El control de órbita más exigente de la flota.** La órbita se mantiene dentro de un "tubo" fijo respecto a la Tierra: 100 m de diámetro RMS de diseño, relajado después a 200 m. Lo exige la interferometría radar (comparar imágenes tomadas desde casi el mismo punto). Fuente: [ESA, aumento del tubo de Sentinel-1A](https://sentinel.esa.int/documents/d/sentinel/esa-eopg-eopgmq-tn-2024-12-increase-of-sentinel-1a-orbital-tube), [Copernicus, órbita de Sentinel-1](https://sentinels.copernicus.eu/web/sentinel/missions/sentinel-1/satellite-description/orbit).
- **Consecuencia para nosotros:** maniobras pequeñas y frecuentes, cerca del ruido de los elementos públicos. Es el caso más difícil de detectar.
- **Sentinel-1A, abril de 2024:** una anomalía en el propulsor del control de inclinación llevó a suspender esas maniobras; desde entonces la inclinación evoluciona libre. Fuente: [Copernicus, cambio de estrategia de control de 1A](https://sentinels.copernicus.eu/-/sentinel-1a-change-in-the-orbit-control-strategy).
- **Sentinel-1A, fin de misión:** operaciones terminadas el 29-30 de junio de 2026. Antes, en junio, maniobras para dejar a 1C y 1D en su configuración nominal (1C se movió entre el 9 y el 23 de junio). Fuentes: [ESA, adiós a Sentinel-1A](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Time_to_say_goodbye_to_Sentinel-1A), [CDSE, fechas de reconfiguración](https://dataspace.copernicus.eu/node/3949), [CDSE, configuración final 1C/1D](https://dataspace.copernicus.eu/node/4010).
- **Sentinel-1B:** fallo de alimentación del radar el 23-12-2021, fin de misión el 03-08-2022; órbita bajada unos km para dejar sitio a 1C/1D, bajada activa después y pasivado el 12-09-2024. Reentrada no controlada en menos de 25 años. Fuentes: [ESA, Sentinel-1B vuelve a la Tierra](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Sentinel-1B_journeys_back_to_Earth), [Copernicus, 1B pasivado](https://sentinels.copernicus.eu/-/sentinel-1b-successfully-passivated).

### Sentinel-2 (óptico)
- Dos satélites a 180° en la misma órbita; 7,25 años de vida, consumibles y baterías para 12 años incluida la retirada. Fuente: [ESA, descripción del satélite](https://sentinel.esa.int/web/sentinel/missions/sentinel-2/satellite-description), [ESA, operaciones de Sentinel-2](https://www.esa.int/enabling_support/operations/sentinel-2_operations).
- 123 kg de combustible por satélite. Fuente: [ESA, operaciones de Sentinel-2](https://www.esa.int/Our_Activities/Operations/Sentinel-2_operations).
- **Para el catálogo:** mantenimiento de la traza en el suelo (la imagen debe caer en la misma rejilla). Esperamos la sierra que vimos: empujones de decenas de metros cada pocas semanas.
- **Pregunta abierta:** con 2C en órbita, ¿qué papel tiene 2A ahora? **[verificar en noticias de Copernicus]**.

### Sentinel-3 (océano y tierra)
- 814,5 km "de referencia", 98,65°, 10:00 en el nodo descendente, 27 días, órbita de excentricidad congelada (e = 0,001148, argumento del perigeo 90°). Fuentes: [Sentinel-3, características de la órbita](https://sentinel.esa.int/web/sentinel/user-guides/sentinel-3-altimetry/coverage/orbit-characteristics), [CNES, satélites Sentinel-3](https://cnes.fr/projets/sentinel-3/satellites).
- Ocho propulsores de hidracina de 1 N para maniobras **dentro y fuera del plano**. Fuente: [SentiWiki, misión S3](https://sentiwiki.copernicus.eu/web/s3-mission).
- **Sentinel-3C:** lanzado el 15-09-2026 junto a FLEX en Vega-C (VV30). Sentinel-3C se separó primero y FLEX una hora después. Plan: FLEX vuela primero en tándem con 3A y después **3C se mueve para sustituir a 3A** en ese tándem. Fuentes: [ESA, lanzamiento de FLEX y Sentinel-3C](https://www.esa.int/Applications/Observing_the_Earth/FLEX_and_Sentinel-3C_launched), [nota de prensa](https://www.esa.int/Newsroom/Press_Releases/FLEX_and_Sentinel-3C_launched).
- **Para el catálogo:** las maniobras que vemos en 3C son su puesta en órbita, y vendrá más: el traslado de 3C al tándem con FLEX. Y 3A podría moverse cuando deje ese papel. Es un período lleno de eventos verificables.

### Sentinel-5P (atmósfera)
- 824 km, 13:30 en el nodo ascendente, 82 kg de combustible, vida mínima de 7 años y consumibles para 10. Fuentes: [ESA, datos de Sentinel-5P](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-5P/Facts_and_figures), [ESA, operaciones](https://www.esa.int/Enabling_Support/Operations/Sentinel-5P_operations).
- Volaba en formación con el Suomi-NPP de EE. UU. Según una presentación de CEOS, esa formación terminaba en el cuarto trimestre de 2026, con operaciones aseguradas hasta finales de 2027. Fuente: [CEOS AC-VC-22](https://ceos.org/document_management/Virtual_Constellations/AC-VC/Meetings/AC-VC-22/Presentations/AC-VC_3.3_Hummel_V1.pdf).
- **Para el análisis:** medimos que su hora de paso deriva unos 13 minutos al año. Si la formación terminó, encaja con un relajamiento del control de inclinación. **Hipótesis**, hay que contrastarla con el histórico.

### Sentinel-6 (altimetría, nivel del mar)
- 1.336 km, 66°, repetición de 10 días: la órbita de referencia del nivel del mar desde 1992. No es heliosíncrona a propósito. 1.191 kg con 230 kg de combustible, vida mínima de 5,5 años. Fuente: [ESA, datos de Sentinel-6](https://esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-6/Facts_and_figures). **[verificar: CNES da 1.420 kg por satélite]** ([CNES](https://cnes.fr/index%2Ephp/en/projects/sentinel-6)).
- 6A el 21-11-2020, 6B el 17-11-2025 (16-11 en hora de California). Fuentes: [ESA, lanzamiento de 6B](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-6/Sentinel-6B_launched_to_extend_record_of_sea-level_rise), [NASA](https://science.nasa.gov/?p=1124834).
- **Para el catálogo:** casi sin rozamiento; las maniobras serán raras y deliberadas. 6B suele volar unos meses en tándem con 6A para la calibración cruzada **[verificar fechas]**: buscar ese tándem y la salida de él en el histórico.

### Landsat 8 y 9 (óptico + térmico, EE. UU.)
- 705 km, 98,2°, 16 días por satélite y 8 entre los dos; nodo descendente hacia las 10:00–10:12. Vida de diseño de 5 años, consumibles para 10. Fuentes: [NASA, Landsat 9](https://science.nasa.gov/mission/landsat-9), [USGS, Landsat 9](https://www.usgs.gov/landsat-missions/landsat-9?page=4).
- USGS nombra explícitamente dos tipos de maniobra: **"inclination burns"** y **"drag makeup maneuvers"**. Fuente: [USGS, adquisiciones Landsat](https://www.usgs.gov/landsat-missions/landsat-acquisitions).
- **Para el catálogo:** es el caso de libro (la sierra más limpia) y confirma dos tipos de maniobra con nombre oficial. Las de inclinación se verán en la inclinación, no en la altura: hay que medirla también.

### PAZ (radar, España)
- 514 km, 97,44°, crepúsculo (18:00 en el nodo ascendente), 11 días; en la misma órbita que TerraSAR-X y TanDEM-X, formando constelación con ellos. Vida de 5,5 años, 1.200 kg. Fuentes: [eoPortal, PAZ](https://www.eoportal.org/satellite-missions/paz), [DLR, PAZ](https://www.dlr.de/en/rb/research-operation/missions/earth-observation-science/paz), [Airbus](https://www.airbus.com/sites/g/files/jlcbta136/files/3e049b5f7a5059907cf1e657b4625ea6_Press-Release-SPACE-SYSTEMS-22022018-EN.pdf).
- **Para el análisis:** lleva más de 8 años en órbita, frente a los 5,5 de diseño. Es el más bajo de la flota y el que más combustible gasta en compensar el rozamiento: el candidato perfecto para medir "presupuesto de Δv frente a diseño".
- **Idea:** añadir TerraSAR-X y TanDEM-X a la flota. Comparten órbita con PAZ y harían posible un análisis de constelación.

## Aviso sobre la "altura nominal"
La altura que publica cada misión **no se mide igual** que nuestra `mean_altitude_km` (semieje medio SGP4 menos radio ecuatorial):
- Sentinel-3 dice "814,5 km de referencia"; nuestra altura media sale distinta **[poner la cifra medida]**.
- Son definiciones distintas: elementos osculadores o medios, distinto radio de referencia, altura sobre el elipsoide a lo largo de la órbita.

**Para el análisis:** nunca comparar altura nominal y medida en valor absoluto; comparar **variaciones**, o convertir primero a la misma definición. Es un buen párrafo para el artículo.
