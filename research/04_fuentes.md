# 04 · Fuentes para la fase C

## Clima espacial · GFZ Potsdam (en producción)

**Qué es.** Los dos motores del rozamiento, medidos desde el suelo:
- **F10.7**: emisión de radio del Sol a 10,7 cm, medida al mediodía en Penticton (Canadá). Sustituye al ultravioleta extremo, que calienta la termosfera. Lento: sigue el ciclo de 11 años y la rotación solar de 27 días. Se usa el **observado** (lo que llega a la Tierra), no el corregido a 1 UA.
- **Kp / ap / Ap**: perturbación del campo magnético medida por 13 observatorios de latitudes medias. Marca las tormentas, que calientan la termosfera desde los polos en horas. Kp y ap cada 3 h; Ap es la media diaria.

**Cómo viene.** Un único fichero de texto, `Kp_ap_Ap_SN_F107_since_1932.txt` (~4 MB, una fila por día desde 1932), que GFZ **regenera entero cada día** y corrige hacia atrás. 28 campos separados por espacios; `-1` = hueco. [Formato](https://kp.gfz.de/app/format/Kp_ap_Ap_SN_F107_format.txt) · [descarga](https://kp.gfz.de/en/data).

**Lo que midió la exploración (cuaderno 05, 26-12-2026)**
- 34.693 días, de 1932-01-01 al día anterior.
- **Ventana provisional:** Kp provisional los últimos **54 días**; manchas solares los últimos **177**. F10.7 no lleva indicador.
- El `nowcast` (30 días) es idéntico al histórico salvo ±1 en manchas: **se usa solo el histórico**.
- Huecos desde 2013: 10 días sin F10.7, 1 sin manchas. Se quedan como nulos.
- F10.7 empieza en 1947: antes es nulo.

**Decisiones de diseño**
- **Bronce = una tabla que se sobrescribe entera** en cada carga. Las correcciones de la fuente no se versionan: la fuente ya las guarda y a nosotros solo nos interesa el mejor valor.
- **La ingesta valida antes de sobrescribir** (empieza en 1932, sin saltos, al día, nunca menos filas que las que ya hay). Si falla, bronce no se toca y landing se queda para inspeccionar.
- **Las manchas solares no pasan a silver**: F10.7 cubre el ciclo y su licencia es CC BY-NC. Siguen en bronce porque los datos no se publican.
- **Silver con dos granos:** `space_weather_daily` (F10.7, Ap) y `geomagnetic_activity` (Kp y ap cada 3 h, para situar una tormenta frente a la época de cada juego de elementos).

**Licencia.** Kp/ap en CC BY 4.0; manchas en CC BY-NC 4.0; F10.7 **[verificar]**. Cita: Matzka et al. (2021), *Space Weather*.

**Certificados en Windows.** El Python de uv no validaba el certificado de GFZ; se resuelve con `truststore` (valida con el sistema). Nunca desactivar la verificación.

## Propiedades físicas de los satélites: ESA DISCOS
Masa, forma, dimensiones y sección transversal por objeto, con API. ESA da acceso gratuito al público. Con la sección y la masa se obtiene el coeficiente balístico, y el BSTAR deja de ser un número de ajuste. **[verificar: registro necesario y condiciones de redistribución]**.

## Aproximaciones: Space-Track `cdm_public`
Disponible con la cuenta básica, pero solo con el subconjunto público de avisos y con un límite de consultas estricto (según una especificación de terceros, 3 al día para el conjunto completo). **Acción:** una sola consulta filtrando por nuestros 16 NORAD para ver cuántos eventos hay. Si son pocos, solo sirven como contexto del catálogo.

## Eventos conocidos: noticias oficiales
No es una API: es un *seed* mantenido a mano (`known_events.csv`) con los eventos de las noticias de ESA, Copernicus y USGS. Es la verdad de referencia del catálogo.

## Histórico de Space-Track (fase D)
Se descarga una sola vez **por satélite, sin filtro de fechas**, para recibir todas sus publicaciones. Se reparten en las mismas particiones `creation_day` y el incremental sigue después como hasta ahora. Volumen estimado: menos de 500.000 filas para los 16 satélites, nada para DuckDB.
