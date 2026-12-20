-- Contrato de unidades: el semieje calculado con Kepler desde el movimiento medio
-- debe coincidir con el que publica Space-Track (tolerancia: 1 metro).
-- Si falla, hemos entendido mal alguna unidad (vueltas/día, km...).
with calc as (
    select
        gp_id,
        semi_major_axis_km,
        pow(
            {{ var('mu_km3_s2') }} / pow(mean_motion_rev_day * 2 * pi() / 86400, 2),
            1.0 / 3
        ) as semi_major_axis_kepler_km
    from {{ ref('orbital_elements') }}
)

select *
from calc
where abs(semi_major_axis_kepler_km - semi_major_axis_km) > 0.001
