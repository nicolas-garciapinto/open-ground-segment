# 02 · Taxonomía de maniobras

> Qué maniobras hace un satélite de observación de la Tierra, para qué, y qué huella deja en los elementos orbitales públicos.
> Es la base del catálogo: cada tipo de evento del catálogo tiene que estar aquí, con su huella y su ejemplo.

## La física en una tabla

Un encendido cambia la velocidad en una dirección. Qué elementos cambian depende de **la dirección** del empujón y de **dónde** de la órbita se da (ecuaciones de Gauss, en versión cualitativa):

| Dirección del empujón | Dónde | Qué cambia sobre todo | Huella en nuestros datos |
|---|---|---|---|
| A lo largo de la trayectoria (adelante o atrás) | cualquier punto | **semieje** (altura, periodo) | salto de Δa; con Δv ≈ v·Δa/(2a) |
| A lo largo de la trayectoria | elegido | excentricidad y perigeo, además del semieje | cambios en `eccentricity` y `arg_of_perigee_deg` |
| Radial (hacia fuera o hacia la Tierra) | cualquier punto | excentricidad y perigeo, apenas el semieje | Δe sin Δa apreciable |
| Perpendicular al plano | en los **nodos** (cruce del ecuador) | **inclinación** | salto de `inclination_deg` |
| Perpendicular al plano | a 90° de los nodos | **orientación del plano** (RAAN) | salto en la deriva del nodo |

Dos consecuencias prácticas:
- Mirar solo la altura **no basta**. Las maniobras de inclinación (Landsat las hace, y Sentinel-1A dejó de hacerlas en 2024) apenas mueven la altura.
- Cambiar el plano es caro: hace falta mucho Δv para poco ángulo. Por eso esas maniobras son raras y se planifican con cuidado.

## Tipos de maniobra por fase de vida

| Fase | Tipo | Para qué | Huella | Ejemplo en nuestra flota |
|---|---|---|---|---|
| **Puesta en órbita** | Adquisición de la órbita de referencia | El lanzador deja el satélite cerca, no exactamente; se corrige en varios pasos | Escalones grandes de Δa (km, m/s), a menudo decrecientes | Sentinel-3C, desde sept 2026 |
| | Fase en la constelación | Colocarse a X grados de su gemelo en la misma órbita | Varios Δa de signo opuesto separados por días (subir para retrasarse, bajar para adelantarse) | Sentinel-1C, 9–23 jun 2026 **[ver en el histórico]** |
| **Operación** | Compensar el rozamiento | Recuperar la altura que se come la atmósfera | Diente de sierra: caída lenta y salto positivo | Landsat, PAZ, Sentinel-2 |
| | Control de inclinación | Mantener la hora de paso (heliosíncronas) | Salto de inclinación, casi sin Δa | Landsat ("inclination burns") |
| | Control fino del tubo | Interferometría (Sentinel-1) | Muchos encendidos pequeños, en el límite del ruido | Sentinel-1C/1D **[ver si se distinguen del ruido]** |
| | Evitar una colisión | Alejarse de un objeto | Ida y vuelta en pocos días (Δa de signos opuestos) | Por buscar en el histórico |
| | Reconfiguración de la constelación | Cambiar el papel de un satélite (tándem, relevo) | Secuencias de fase como en la puesta en órbita | 3A/3C/FLEX **[por venir]**; 1A/1C/1D jun 2026 |
| **Fin de vida** | Despejar la órbita | Dejar sitio a los sustitutos | Bajada de unos km | Sentinel-1B (2022–2024) |
| | Bajada para reentrar | Cumplir la regla de los 25 años | Escalones negativos grandes y repetidos | Sentinel-1A, escalones de ~1,7 km **[confirmar que es retirada: misión terminada en jun 2026]** |
| | Pasivación | Vaciar tanques y baterías | Ninguna maniobra después: solo rozamiento | Sentinel-1B desde sept 2024 |

## Lo que **no** es una maniobra pero lo parece
El catálogo tiene que saber descartar:
- **Ruido de estimación:** unos metros de Δa entre juegos consecutivos; hay que medirlo por satélite.
- **Rebote tras una maniobra:** los primeros juegos después de un encendido son peores, porque la órbita se está reestimando.
- **Tormentas geomagnéticas:** el rozamiento se dispara durante horas o días y la caída se acelera. Es una caída anómala, no una maniobra, y por eso hace falta el clima espacial.
- **Cambios de identidad:** los primeros días tras un lanzamiento doble, un NORAD puede llevar los elementos del otro satélite (FLEX y Sentinel-3C).

## Qué necesitamos para detectarlas
1. **Más elementos que el semieje:** excentricidad, argumento del perigeo, inclinación y deriva del nodo en `orbit_measurements`. Hoy solo derivamos Δa.
2. **El ruido de cada satélite**, medido sobre el histórico.
3. **El modelo de caída esperada por rozamiento**, a partir del clima espacial, para que una tormenta no se confunda con nada y una caída anómala se pueda señalar.
4. **La ficha de misión:** qué tipos de maniobra son esperables en cada misión y con qué cadencia.
5. **Eventos conocidos con fuente oficial**, como verdad de referencia para validar (ver la especificación del catálogo).
