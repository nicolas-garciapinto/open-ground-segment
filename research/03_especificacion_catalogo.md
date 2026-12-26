# 03 · Especificación del catálogo de maniobras (borrador)

> Antes de escribir una línea de código: qué es un evento, qué guarda, cómo se decide y cómo sabemos que acierta.

## Principios
- **Separado de las medidas.** El catálogo es una capa nueva en gold (`gold/maneuvers/`) que **lee** `orbit_measurements`. Las medidas no cambian; las reglas viven aquí.
- **Reglas versionadas.** Cada evento lleva la versión de la regla que lo generó. Cambiar una regla y reconstruir tiene que ser trivial y comparable ("con la v2 aparecen 14 eventos más en PAZ").
- **Confianza, no verdad.** Cada evento lleva un nivel de confianza y la evidencia (los `gp_id` que lo sostienen). Nada de afirmar la causa: el *tipo* se infiere de la huella; la *causa* solo si hay fuente externa.
- **Validado contra eventos conocidos.** Un conjunto pequeño de eventos con fuente oficial actúa como verdad de referencia.

## Grano y campos

`maneuver_events`: una fila por evento detectado.

| Campo | Qué es |
|---|---|
| `event_id` | Clave estable: satélite + inicio de la ventana + versión de la regla |
| `norad_cat_id` | Satélite |
| `window_start_utc`, `window_end_utc` | Entre qué dos épocas ocurrió (no sabemos el instante exacto: solo que fue entre dos juegos) |
| `delta_a_m`, `delta_e`, `delta_i_deg`, `delta_raan_drift` | Cambio de cada elemento a través del evento, descontada la evolución natural |
| `delta_v_equivalent_cm_s` | Δv mínimo compatible con el cambio |
| `maneuver_type` | De la taxonomía: `drag_makeup`, `inclination_control`, `orbit_acquisition`, `phasing`, `collision_avoidance_candidate`, `orbit_lowering`, `unknown` |
| `life_phase` | `commissioning`, `operations`, `end_of_life`, según la ficha de misión y las fechas |
| `confidence` | `high`, `medium`, `low` |
| `evidence_gp_ids` | Juegos de elementos que sostienen el evento |
| `rule_version` | Versión de las reglas |
| `known_event_ref` | Si coincide con un evento conocido, su referencia y fuente |

## Cómo se decide (v1, por validar con el histórico)
1. **Candidatos:** pares de juegos consecutivos donde algún elemento se sale más de *k* veces del ruido de ese satélite, una vez descontada la caída esperada por rozamiento.
2. **Fusión:** candidatos a menos de *N* horas se agrupan en un evento (encendidos en varias partes y rebotes posteriores).
3. **Tipo:** según qué elementos cambiaron y en qué proporción (tabla de la taxonomía), más la fase de vida.
4. **Confianza:** alta si el salto es grande frente al ruido y los juegos siguientes lo confirman; baja si está en el límite o hay un hueco de datos.

*k* y *N* son parámetros por misión, calibrados con el histórico. No se eligen a ojo.

## Eventos conocidos (verdad de referencia, primera lista)

| Satélite | Evento | Fechas | Fuente |
|---|---|---|---|
| Sentinel-1C | Fase para reanudar la revisita de 6 días con 1D | 9–23 jun 2026 | [CDSE](https://dataspace.copernicus.eu/node/3949) |
| Sentinel-1A | Fin de operaciones (y después, bajada) | 29–30 jun 2026 | [ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Time_to_say_goodbye_to_Sentinel-1A) |
| Sentinel-1A | Suspensión del control de inclinación | desde mediados de abr 2024 | [Copernicus](https://sentinels.copernicus.eu/-/sentinel-1a-change-in-the-orbit-control-strategy) |
| Sentinel-1B | Bajada para despejar la órbita, después bajada activa y pasivación | 2022 → 12 sep 2024 | [ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Sentinel-1B_journeys_back_to_Earth) |
| Sentinel-3C | Puesta en órbita tras el lanzamiento | desde 15 sep 2026 | [ESA](https://www.esa.int/Applications/Observing_the_Earth/FLEX_and_Sentinel-3C_launched) |
| Sentinel-6B | Puesta en órbita | desde 17 nov 2025 | [ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-6/Sentinel-6B_launched_to_extend_record_of_sea-level_rise) |

Se mantendrá como un *seed* (`known_events.csv`) con fecha, tipo y fuente, y crecerá con el histórico.

## Preguntas abiertas
- ¿Hay en Space-Track avisos de aproximación (`cdm_public`) para nuestra flota? Sin eso, `collision_avoidance_candidate` solo puede ser una sospecha por la forma (ida y vuelta).
- ¿Cuánto ruido tienen los elementos de cada satélite a lo largo de los años? ¿Mejora o empeora con el tiempo o con la actividad solar?
- ¿Publican los operadores calendarios de maniobras? Si alguno lo hace, sería la mejor verdad de referencia.
- ¿Se puede ver el control fino de Sentinel-1 con elementos públicos, o queda por debajo del ruido? Es una respuesta valiosa en sí misma.
