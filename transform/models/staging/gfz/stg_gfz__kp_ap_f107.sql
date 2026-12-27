-- Staging: one row per day. Only types, names and gaps (-1 → null); no logic.
with source as (
    select * from {{ source('gfz', 'kp_ap_f107') }}
)

select
    make_date(cast(YYY as integer), cast(MM as integer), cast(DD as integer))  as day_utc,

    -- Bartels rotation: 27-day periods (what the Sun takes to rotate, seen from the Earth)
    cast(BSR as integer)                                as bartels_rotation,
    cast(DB as integer)                                 as bartels_day,

    -- Kp and ap of each 3-hour interval (1 = 00–03 UT … 8 = 21–24 UT)
    {% for i in range(1, 9) %}
    nullif(cast(KP{{ i }} as double), -1)               as kp_{{ i }},
    {% endfor %}
    {% for i in range(1, 9) %}
    nullif(cast(AP{{ i }} as integer), -1)              as ap_{{ i }},
    {% endfor %}

    nullif(cast(AP_DAILY as integer), -1)               as ap_daily,
    nullif(cast(SN as integer), -1)                     as sunspot_number,   -- CC BY-NC: does not reach silver
    nullif(cast(F107OBS as double), -1)                 as f107_obs_sfu,
    nullif(cast(F107ADJ as double), -1)                 as f107_adj_sfu,

    -- 0 = Kp and SN provisional · 1 = Kp definitive, SN provisional · 2 = both definitive
    cast(D as integer)                                  as definitive_flag,

    -- audit
    -- Temporary: files loaded before the audit columns were unified call it _downloaded_at. columns() picks whichever
    -- of the two the file has. Once GFZ has been loaded again, this is just _ingested_at.
    cast(columns('^(_ingested_at|_downloaded_at)$') as timestamptz) as _ingested_at

from source
