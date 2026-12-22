-- Contrato de unidades: el semieje que calculamos con Kepler desde el movimiento medio
-- debe coincidir con el que publica Space-Track (que viene redondeado al metro).
-- Tolerancia: 1 m. Si falla, hemos entendido mal alguna unidad o han cambiado la constante gravitatoria.
select gp_id, semi_major_axis_km, semi_major_axis_published_km
from {{ ref('orbital_elements') }}
where abs(semi_major_axis_km - semi_major_axis_published_km) > 0.001
