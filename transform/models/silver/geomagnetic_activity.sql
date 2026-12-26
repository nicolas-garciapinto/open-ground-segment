-- Entidad actividad geomagnética: una fila por tramo de 3 h.
-- El grano propio de Kp y ap. Una tormenta dura horas: el diario la diluye, el tramo la sitúa
-- frente a la época de cada juego de elementos orbitales.
with daily as (
    select * from {{ ref('stg_gfz__kp_ap_f107') }}
),

slots as (
    select
        daily.day_utc,
        slot,                                                                   -- 0 = 00–03 UT … 7 = 21–24 UT
        [{% for i in range(1, 9) %}kp_{{ i }}{{ ", " if not loop.last }}{% endfor %}][slot + 1] as kp,
        [{% for i in range(1, 9) %}ap_{{ i }}{{ ", " if not loop.last }}{% endfor %}][slot + 1] as ap,
        daily.definitive_flag >= 1                                              as is_kp_definitive
    from daily
    cross join range(8) as slots(slot)
)

select
    cast(day_utc as timestamp) + to_hours(3 * slot)         as interval_start_utc,
    cast(day_utc as timestamp) + to_hours(3 * (slot + 1))   as interval_end_utc,
    kp,
    ap,
    is_kp_definitive

from slots
-- El día en curso trae los tramos futuros vacíos: no son huecos, aún no han pasado.
where kp is not null or ap is not null
