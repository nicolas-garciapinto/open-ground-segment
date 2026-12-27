-- Contrato de la fuente: Ap es la media de los 8 ap del día, redondeada.
-- Tolerancia: 0,5, lo que quita el redondeo. Si falla, GFZ ha cambiado la definición o nuestra lectura de columnas está desplazada.
with daily as (
    select
        day_utc,
        ap_daily,
        (ap_1 + ap_2 + ap_3 + ap_4 + ap_5 + ap_6 + ap_7 + ap_8) / 8.0 as ap_mean
    from {{ ref('stg_gfz__kp_ap_f107') }}
)

select *
from daily
where ap_mean is not null          -- solo días completos
  and ap_daily is not null
  and abs(ap_daily - ap_mean) > 0.5
