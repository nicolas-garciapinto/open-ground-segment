# Registro de hallazgos

> Cada cosa curiosa que encontramos, con su evidencia y su estado. Es la materia prima del artículo.
> Estado: **confirmado** (dato o fuente oficial) · **hipótesis** (lo sugieren los datos, falta confirmación) · **descartado**.

| # | Hallazgo | Evidencia | Estado |
|---|---|---|---|
| 1 | Un satélite se publicó con el nombre de otra misión sus primeros días: el NORAD 100690 aparece como `FLEX` y después como `SENTINEL-3C` | `silver.orbital_elements.object_name_at_publication`; lanzamiento doble Vega-C VV30, sept 2026 ([ESA](https://www.esa.int/Applications/Observing_the_Earth/FLEX_and_Sentinel-3C_launched)) | Confirmado (dato) |
| 2 | Los nombres del catálogo no son uniformes (`SENTINEL 1A` frente a `SENTINEL-1D`; 6A es `S6 MICHAEL FREILICH`) | `satcat` de Space-Track | Confirmado (dato) |
| 3 | El semieje que publica Space-Track viene redondeado al metro: no sirve para ver el rozamiento; hay que derivarlo del movimiento medio | Cuaderno 04: Δa solo tomaba valores enteros | Confirmado (dato) |
| 4 | Space-Track republica la misma observación con épocas a milisegundos de distancia y elementos casi idénticos | Hasta 0,2 s de diferencia; Landsat 8, Sentinel-1A, 2A, 3A… | Confirmado (dato) |
| 5 | La deriva del plano de Sentinel-6 medida coincide con la fórmula de J2 | −2,077 °/día medido frente a −2,078 teórico | Confirmado (dato) |
| 6 | Sentinel-1B ya no es heliosíncrono: su hora de paso deriva unos 75 min/año | Deriva del nodo +1,037 °/día; fin de misión 2022 y pasivado en sept 2024 ([ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Sentinel-1B_journeys_back_to_Earth)) | Confirmado (dato + fuente) |
| 7 | La hora de paso de Sentinel-5P deriva unos 13 min/año | Deriva del nodo +0,9945 °/día. Posible relación con el fin de la formación con Suomi-NPP en el cuarto trimestre de 2026 ([CEOS](https://ceos.org/document_management/Virtual_Constellations/AC-VC/Meetings/AC-VC-22/Presentations/AC-VC_3.3_Hummel_V1.pdf)) | Hipótesis |
| 8 | Sentinel-1A baja a escalones de ~1,7 km | Gráfica de altura (cuaderno 03); la misión terminó el 29-30 jun 2026 ([ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Time_to_say_goodbye_to_Sentinel-1A)) | Hipótesis fuerte: retirada. Falta la fuente de la bajada |
| 9 | Sentinel-1B decae sin control: −730 m en 90 días | Cuaderno 03; pasivado en sept 2024 | Confirmado (dato + fuente) |
| 10 | Sentinel-3C muestra maniobras de puesta en órbita tras el lanzamiento | Gráfica de altura; lanzamiento 15-09-2026 | Confirmado (dato): puesta en órbita. **[cuantificar escalones con el histórico]** |
| 11 | Space-Track tarda en publicar: mediana de 3,6–7,5 h entre época y publicación, máximo de 78 h | `publication_lag_hours`, cuaderno 03 | Confirmado (dato) |
| 12 | La altura nominal de las misiones no es comparable con la medida | Fichas de misión | Confirmado: son definiciones distintas |
| 13 | La tasa de caída de PAZ sigue a F10.7, incluida la rotación de 27 días: más rápida con F10.7 alto (oct-nov 2026), −3 a −5 m/día con F10.7 ~85 (finales de dic) | Cuaderno 05, sección 5 | Hipótesis: cuantificar con el histórico |
| 14 | La tormenta del 11-05-2024 (Ap 271, la mayor desde 2013) cae dentro de la vida de casi toda la flota | Cuaderno 05, ranking de Ap | Pendiente: ver su huella en cada satélite tras cargar el histórico |
| 15 | Los puntos sueltos de −20 a −55 m/día en PAZ no coinciden con tormentas: son ruido, sobre todo justo después de maniobras | Cuaderno 05, sección 5 | Hipótesis: el catálogo tendrá que filtrarlos |
