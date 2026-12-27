-- Contrato de unidades: el semieje que calculamos con Kepler desde el movimiento medio
-- debe coincidir con el que publica Space-Track (que viene redondeado al metro).
-- Tolerancia: 1 m. Si falla, hemos entendido mal alguna unidad o han cambiado la constante gravitatoria.
-- Antes de 2016 Space-Track publicaba un semieje con un desfase sistemático de 1-4,5 m (Landsat 8, Sentinel-1A y 2A,
-- 2013-2015). Nuestro cálculo no depende de él: el contrato se comprueba desde 2016.
select gp_id, semi_major_axis_km, semi_major_axis_published_km
from {{ ref('orbital_elements') }}
where abs(semi_major_axis_km - semi_major_axis_published_km) > 0.001
  and published_at_utc >= '2016-01-01'
