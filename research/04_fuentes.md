# 04 · Fuentes para la fase C

## Clima espacial (decidido: observado, histórico + diario)

**GFZ Potsdam** (Helmholtz) publica en un solo fichero de texto Kp, ap, Ap, número de manchas solares (SN) y F10.7 desde 1932, actualizado a diario:
- Histórico completo: `https://kp.gfz.de/fileadmin/files_for_gfz_cms/Kp_ap_Ap_SN_F107_since_1932.txt`
- Últimos 30 días, en tiempo casi real: `https://kp.gfz.de/fileadmin/files_for_gfz_cms/Kp_ap_Ap_SN_F107_nowcast.txt`
- También hay un servicio web JSON (`https://kp.gfz.de/app/json/?start=…&end=…&index=…&status=def`) con Kp, ap, Ap, SN y el flujo observado y ajustado.

Fuente: [GFZ, descarga de datos](https://kp.gfz.de/en/data).

Detalles a tener en cuenta:
- Un fichero por día con los **8 valores trihorarios** de Kp y ap: grano diario, con los trihorarios en columnas o en una tabla aparte.
- El propio fichero recomienda **F10.7 observado** (no el ajustado a 1 UA) para estudios de la atmósfera.
- Los valores recientes son provisionales y se sustituyen por los definitivos: es el **mismo patrón bitemporal** que con Space-Track. La ingesta guarda la fecha de descarga y el silver se queda con el valor más reciente de cada día.
- Cita pedida: Matzka et al. (2021). La página no muestra la licencia: **[verificar condiciones de uso antes de publicar]**.

Alternativa para el diario: NOAA SWPC tiene JSON del flujo de 10,7 cm y del Kp, pero solo cubre días o meses recientes y ha anunciado cambios de formato. GFZ cubre las dos necesidades con una sola fuente, así que **NOAA no hace falta por ahora**.

## Propiedades físicas de los satélites: ESA DISCOS
Masa, forma, dimensiones y sección transversal por objeto, con API. ESA da acceso gratuito al público. Con la sección y la masa se obtiene el coeficiente balístico, y el BSTAR deja de ser un número de ajuste. **[verificar: registro necesario y condiciones de redistribución]**.

## Aproximaciones: Space-Track `cdm_public`
Disponible con la cuenta básica, pero solo con el subconjunto público de avisos y con un límite de consultas estricto (según una especificación de terceros, 3 al día para el conjunto completo). **Acción:** una sola consulta filtrando por nuestros 16 NORAD para ver cuántos eventos hay. Si son pocos, solo sirven como contexto del catálogo.

## Eventos conocidos: noticias oficiales
No es una API: es un *seed* mantenido a mano (`known_events.csv`) con los eventos de las noticias de ESA, Copernicus y USGS. Es la verdad de referencia del catálogo.

## Histórico de Space-Track (fase D)
Se descarga una sola vez **por satélite, sin filtro de fechas**, para recibir todas sus publicaciones. Se reparten en las mismas particiones `creation_day` y el incremental sigue después como hasta ahora. Volumen estimado: menos de 500.000 filas para los 16 satélites, nada para DuckDB.
