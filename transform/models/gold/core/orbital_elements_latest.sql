-- La mejor estimación disponible hoy de cada época: la última versión publicada.
-- Una fila por satélite y época. Base para analizar la órbita "con todo lo que se sabe".
-- (Para reproducir lo que se sabía en un momento pasado, usar silver.orbital_elements.)
select * exclude (is_latest_version)
from {{ ref('orbital_elements') }}
where is_latest_version
