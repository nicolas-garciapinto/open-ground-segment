# 00 · Roadmap · Fleet monitoring v2

> La herramienta existe para hacer un análisis; el análisis se publica. Todo lo que use el análisis sale de la plataforma, no de cuadernos sueltos.

| Fase | Qué | Estado |
|---|---|---|
| **A · Plataforma** | ~~Comando único~~ ✅ · dbt incremental · ingesta preparada para el histórico (diseñada, sin ejecutar) | En curso |
| **B · Investigación** | Fichas de misión (01) · taxonomía de maniobras (02) · especificación del catálogo (03) · fuentes (04) · registro de hallazgos | **Borrador hecho, por revisar** |
| **C · Fuentes** | ~~Clima espacial GFZ~~ ✅ · DISCOS en la entidad satélite · seed de eventos conocidos · comprobación de `cdm_public` | En curso |
| **D · Histórico** | Carga completa de Space-Track por satélite + histórico de GFZ | Pendiente |
| **E · Análisis + catálogo v1** | Medidas nuevas (Δe, Δi, deriva del nodo) · ruido por satélite · catálogo calibrado sobre el histórico y validado con eventos conocidos · análisis por misión · Δv medido frente al de diseño · relación con tormentas y ciclo solar | Pendiente |
| **F · Comunicación** | Artículo (el análisis) · post con vídeo corto · repo público · instantánea HTML opcional | Pendiente |
| **Después** | Imágenes (STAC) · capa rápida de tormentas · TerraSAR-X/TanDEM-X junto a PAZ · ML | Ideas |

## Decisiones tomadas
- Sin vista educativa: el contexto va dentro del artículo.
- No es un proyecto para evaluar Space-Track: las órbitas precisas de Copernicus, como mucho, sirven de validación.
- Clima espacial solo observado, sin previsión.
- Ninguna causa como hecho sin fuente oficial.

## Pendientes sueltos
- [ ] Borrar `data/exploracion/` cuando ya no haga falta (descargas del cuaderno 05).
- [ ] Mostrar u ocultar misiones en el globo.
- [ ] Verificar la licencia de F10.7.
