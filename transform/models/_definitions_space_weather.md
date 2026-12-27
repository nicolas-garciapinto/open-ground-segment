{# Space weather definitions. Same mechanism as _definitions.md. #}

{% docs f107_obs_sfu %}
Observed solar radio flux at 10.7 cm, measured daily at local noon in Penticton (Canada), in solar flux units (1 sfu = 10⁻²² W m⁻² Hz⁻¹). A proxy for the Sun's extreme ultraviolet, which heats the thermosphere: higher F10.7 means a denser upper atmosphere and more drag. Around 65–70 at solar minimum, above 200 near maximum. Use this one for atmospheric studies: it is the flux that actually reaches the Earth. It is one measurement a day: a solar flare at that moment contaminates the value of the whole day (seen: 400.7 on 30 July 2024, and above 500 before 2013). The value is kept as published; look at the days around it before using a peak.
{% enddocs %}

{% docs f107_adj_sfu %}
F10.7 corrected to 1 astronomical unit. Removes the ±3 % yearly change in Sun–Earth distance, so it describes the Sun itself rather than what reaches the Earth.
{% enddocs %}

{% docs kp %}
Planetary geomagnetic index for a 3-hour interval, from magnetometers at 13 mid-latitude observatories. Quasi-logarithmic scale from 0 (quiet) to 9 (extreme storm), in thirds (0.333 = "0+", 0.667 = "1−"). Storms heat the thermosphere from the poles within hours and raise drag for days.
{% enddocs %}

{% docs ap %}
Linear equivalent of Kp for the same 3-hour interval, in units of about 2 nT. Unlike Kp it can be averaged.
{% enddocs %}

{% docs ap_daily %}
Daily mean of the eight 3-hour ap values (the Ap index). The usual single number for "how stormy was the day".
{% enddocs %}

{% docs is_kp_definitive %}
True when GFZ has published the definitive Kp/ap for the day. Provisional values (about the last two months) can still change in later loads. F10.7 has no such flag.
{% enddocs %}

{% docs bartels_rotation %}
Bartels rotation number: consecutive 27-day periods since 8 February 1832, the Sun's rotation as seen from the Earth. Active regions return every rotation, so F10.7 and storms tend to repeat with this period.
{% enddocs %}

{% docs bartels_day %}
Day within the Bartels rotation, from 1 to 27.
{% enddocs %}
