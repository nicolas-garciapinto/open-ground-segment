# Findings

What we have found in the data, with its evidence and its status. `Vnn` are the queries of `scripts/validate_history.sql`, run on the full history in December 2026.

Status: **confirmed** (data or official source) · **hypothesis** (the data suggest it, confirmation missing) · **open** (seen, not explained).

## The source: Space-Track

| Finding | Evidence | Status |
|---|---|---|
| A satellite was published under the name of another mission in its first days: NORAD 100690 appears as `FLEX` and then as `SENTINEL-3C` | V17; double launch Vega-C VV30, September 2026 ([ESA](https://www.esa.int/Applications/Observing_the_Earth/FLEX_and_Sentinel-3C_launched)) | Confirmed (data) |
| Catalogue names are not uniform (`SENTINEL 1A` against `SENTINEL-1D`; 6A is `S6 MICHAEL FREILICH`) | Space-Track `satcat` | Confirmed (data) |
| The published semi-major axis is too coarse to see drag, and its criterion changes over time: −4 m of offset in 2013–2014; truncated to the metre in 2015–2020 (median 0.5 m, max 1 m); rounded since 2021 (max 0.5 m). It has to be derived from the mean motion | V10 | Confirmed (data) |
| The same observation is republished with an epoch that moves slightly and nearly identical elements: usually by milliseconds, up to 52.6 s in the widest group (Sentinel-3B) | V05, V05b | Confirmed (data) |
| There are days of mass republication: 2018-07-28, 2020-03-28 (names such as «TBA» come back), 2021-07-16 (the whole fleet published more than 10 days late), 2025-08-12 and 14, 2026-09-20 | V15, V17 | Confirmed (data) |
| April 2017 has fewer publications for the whole fleet, with gaps of up to 9.5 days | V02, V04 | Confirmed (data); the cause is in the source |
| Space-Track takes hours to publish: median of 3.6–7.5 h between epoch and publication depending on the satellite, up to 78 h | 90 days of data, September–December 2026 | Confirmed (data) |
| Sentinel-3C was first published about 6 days after its launch and then had a gap of 249 h | 90 days of data; V02, V03 | Confirmed (data) |
| There are gaps of days outside orbit acquisition too: 109 h in PAZ, 65 h in Sentinel-2C | 90 days of data; V02 | Confirmed (data) |
| Landsat 8 has element sets published before their own epoch (2013, hours ahead; 2016–2017, about ten days ahead) | V14 | Data confirmed; cause unknown. Possibly predicted orbits |
| Sentinel-2A, 2026-02-25: a 14-day gap, a jump of 2 km, an inclination step and its highest eccentricity, all on the same day. It fits the **tandem campaign with Sentinel-2B**: Copernicus announced 2A out of nominal acquisitions from 13 January to 8 March 2026, with tandem data from 2 to 22 February | V02, V07, V09, V16; [Copernicus](https://dataspace.copernicus.eu/node/2916) | Hypothesis: a manoeuvre to leave the tandem, not a bad element set. The exact manoeuvre dates are missing, and so is why V16 sees the next element set undo the jump |
| Landsat 8, 2020-09-25: an isolated jump of −2.8 km and its highest eccentricity | V09, V16 | Hypothesis: a bad element set |

## The orbits

| Finding | Evidence | Status |
|---|---|---|
| The measured rotation of the orbital plane follows the J2 formula, with a small and systematic difference: 0.0012–0.0015 °/day below in every sun-synchronous satellite, 0.0008 above in Sentinel-6 | V08 | Confirmed (data): the simple formula lacks a term |
| The altitude is kept in a window of 4–9 m from year to year in most of the fleet; 123 m in Sentinel-5P, whose control is looser | V06 | Confirmed (data) |
| The nominal altitude of the missions cannot be compared with the measured one | [missions.md](missions.md) | Confirmed: they are different definitions |
| Sentinel-1A, inclination with control (2020–2023): it swings about 0.0013° within the year, with no trend. Without control (2024–2025): it swings about 0.0038°, with a net drift of −0.0006 to −0.0012° a year | V12 | Confirmed (data). Cause: hypothesis, solar perturbation |
| Sentinel-1A comes down in steps of ~1.7 km since the end of its mission on 29–30 June 2026 | V11; [ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Time_to_say_goodbye_to_Sentinel-1A) | Strong hypothesis: disposal. A source for the lowering is missing |
| Sentinel-1B while its radar had failed (December 2021 to the start of its lowering): **no manoeuvre visible above about 7 m of semi-major axis** (largest change +6.8 m in 721 observations). ESA states that orbit control went on as routine, once a week. It is the **first measure of the detection limit**: a tangential push of up to ~4 mm/s goes unseen | V13; ESA status reports [400](https://sentinels.copernicus.eu/documents/247904/4742744/Sentinel-1-Mission_Status_Report_400-Period-29_Mar-4_Apr_2022.pdf) and [406](https://sentinels.copernicus.eu/documents/247904/4742744/Sentinel-1-Mission_Status_Report_406-Period-17-30_May_2022.pdf) | Confirmed (data and source) |
| Sentinel-1B only works as negative control since its passivation on 2024-09-12: until then it was being lowered | V13; [ESA](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Sentinel-1B_journeys_back_to_Earth) | Confirmed (source and data) |
| Sentinel-1B decays without control: −730 m in 90 days at the end of 2026 | 90 days of data; passivated in September 2024 | Confirmed (data and source) |
| Sentinel-1B is no longer sun-synchronous: its local time drifts about 75 min a year | Drift of the node of +1.037 °/day at the end of 2026 | Confirmed (data and source) |
| The local time of Sentinel-5P drifts about 13 min a year | Drift of the node of +0.9945 °/day at the end of 2026. Possibly related to the end of its formation with Suomi-NPP ([CEOS](https://ceos.org/document_management/Virtual_Constellations/AC-VC/Meetings/AC-VC-22/Presentations/AC-VC_3.3_Hummel_V1.pdf)) | Hypothesis |
| Sentinel-3C shows orbit acquisition manoeuvres after its launch | V11; launch on 2026-09-15 | Confirmed (data) |

## Space weather and drag

| Finding | Evidence | Status |
|---|---|---|
| The storm of 11 May 2024 (Ap 271, Kp 9) made the fall by drag about 3 times faster between 500 and 830 km, and it stayed high for days. No effect at 1,338 km (Sentinel-6A) | V25, V26 | Confirmed (data) |
| Six days have F10.7 above 500, all before 2013: 2001-04-06, 2001-12-28, 2003-11-04 (end of the Halloween storms), 2005-09-09, 2006-12-06 and 2011-03-07. They coincide with large solar flares. Since 2013 the highest flare-contaminated day is 2024-07-30, with 400.7 | V20, V20b | Values confirmed (data). The flare of each day is still to be checked against the GOES list |
| Sentinel-3B fell at −16.7 m/day in the storm of May 2024, against −6.4 of 3A at the same altitude. **It was not a manoeuvre:** the DORIS log has none of 3B between 25 April and 15 May 2024, and the storm window goes from 10 to 13 May | V25; [DORIS manoeuvre file of 3B](https://ids-doris.org/documents/BC/satellites/s3bman.txt) | Open. To check next: a bad element set. V25 leaves out rises of more than 10 m, so if a set drops and the next one recovers, only the drop counts |
| The fall of PAZ follows F10.7, 27-day rotation included: faster in October–November 2026 with F10.7 high, −3 to −5 m/day at the end of December with F10.7 at about 85 | 90 days of data | Hypothesis: to quantify with the history |
| The loose points of −20 to −55 m/day in PAZ do not match storms: they are noise, above all just after manoeuvres | 90 days of data | Hypothesis: the catalogue will have to filter them |
| GFZ keeps Kp provisional for about 54 days and sunspots for about 177; its 30-day `nowcast` file adds nothing over the full one | V19; comparison of both files, 2026-12-26 | Confirmed (data) |

## Pending decisions

**Tolerance of `is_published_before_epoch`.** Today any element set published before its epoch is flagged and left out of gold, even by seconds. Some cases of Landsat 8 are 0.0 hours ahead (V14), which may be clock rounding and not a predicted orbit. Option: flag only from a margin, for example 1 hour. Before deciding, look at how the lead times are distributed: whether there is a clear gap between seconds and hours. **The code has not changed.**

## Notes for future sources

**Copernicus image catalogue (STAC).** Searching needs no account: `https://stac.dataspace.copernicus.eu/v1/search`, collection `sentinel-2-l2a`, with GeoJSON coordinates as [longitude, latitude].
- One pass appears several times: MGRS tiles overlap by about 10 km, so a point near an edge falls in two or more. Group by satellite and minute to count passes.
- A tile is not a swath: a point can be inside a tile and outside the image (high `statistics.nodata`).
- At the edge of the 290 km swath of Sentinel-2, the satellite is about 78° above the horizon of the observer.
- Over 30 days on one point, every daytime pass predicted with SGP4 had its image; the ones without image were at night.

**ESA DISCOS.** Mass, shape, size and cross-section per object, with an API and free access. With mass and cross-section the ballistic coefficient can be computed, and BSTAR stops being just a fitted number. **[to verify: registration and redistribution terms]**
