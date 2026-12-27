# Mission sheets

What each mission is designed to do, to compare it later with what we measure.
Every figure carries its source. What is not confirmed is marked **[to verify]**. Last review: 2026-12-27.

## Summary

| Mission | Satellites (launch) | Nominal orbit | Local time | Repeat cycle | Design life | Propellant | Operator |
|---|---|---|---|---|---|---|---|
| Sentinel-1 | 1A (2014-04-03), 1B (2016-04-25), 1C (2024-12-05), 1D (2025-11-04) | ~693 km, sun-synchronous, dawn-dusk | 18:00 ascending node | 12 days (6 with two satellites) | 7.25 years, consumables for 12 | 130 kg of hydrazine **[to verify: another source gives a dry mass of 2,146 kg out of 2,300]** | ESA/ESOC |
| Sentinel-2 | 2A (2015-06-23), 2B (2017-03-07), 2C (2024-09-05) | 786 km | 10:30 descending node | 10 days (5 with two) | 7.25 years, consumables for 12 | 123 kg (disposal included) | ESA/ESOC |
| Sentinel-3 | 3A (2016), 3B (2018), 3C (2026-09-15) | 814.5 km "reference", 98.65°, frozen eccentricity | 10:00 descending node | 27 days | **[to verify]** | **[to verify]** | ESA + EUMETSAT |
| Sentinel-5P | 5P (2017-10-13) | 824 km | 13:30 ascending node | 16 days | at least 7 years, consumables for 10 | 82 kg | ESA/ESOC |
| Sentinel-6 | 6A Michael Freilich (2020-11-21), 6B (2025-11-17) | 1,336 km, 66°, **not sun-synchronous** | drifts | 10 days | at least 5.5 years (+2 of extension) | 230 kg | ESA/EUMETSAT/NASA/NOAA |
| Landsat | 8 (2013-02-11), 9 (2021-09-27) | 705 km, 98.2° | ~10:00–10:12 descending node | 16 days (8 with both) | 5 years, consumables for 10 | **[to verify]** | USGS/NASA |
| PAZ | PAZ (2018-02-22) | 514 km, 97.44°, dawn-dusk | 18:00 ascending node | 11 days | 5.5 years | **[to verify]** | Hisdesat |

## What matters for the manoeuvre catalogue, by mission

### Sentinel-1 (radar, interferometry)
- **The strictest orbit control of the fleet.** The orbit is kept inside a "tube" fixed to the Earth: 100 m RMS in diameter by design, later relaxed to 200 m. Radar interferometry demands it (comparing images taken from almost the same point). Sources: [ESA, increase of the Sentinel-1A orbital tube](https://sentinel.esa.int/documents/d/sentinel/esa-eopg-eopgmq-tn-2024-12-increase-of-sentinel-1a-orbital-tube), [Copernicus, Sentinel-1 orbit](https://sentinels.copernicus.eu/web/sentinel/missions/sentinel-1/satellite-description/orbit).
- **What it means for us:** small and frequent manoeuvres, close to the noise of public elements. It is the hardest case to detect.
- **Sentinel-1A, April 2024:** an anomaly in the inclination control thruster led to suspending those manoeuvres; the inclination has evolved freely since then. Source: [Copernicus, change in the 1A orbit control strategy](https://sentinels.copernicus.eu/-/sentinel-1a-change-in-the-orbit-control-strategy).
- **Sentinel-1A, end of mission:** operations ended on 29–30 June 2026. Earlier that month, manoeuvres left 1C and 1D in their nominal configuration (1C moved between 9 and 23 June). Sources: [ESA, goodbye to Sentinel-1A](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Time_to_say_goodbye_to_Sentinel-1A), [CDSE, reconfiguration dates](https://dataspace.copernicus.eu/node/3949), [CDSE, final 1C/1D configuration](https://dataspace.copernicus.eu/node/4010).
- **Sentinel-1B:** power failure of the radar on 2021-12-23 (its 28 V supply; the most probable cause is the soldering used to repair a ceramic capacitor, [The Register, quoting ESA](https://www.theregister.com/2022/08/03/bye_bye_sentinel_1b)), end of mission on 2022-08-03; orbit lowered by a few kilometres to make room for 1C/1D, actively lowered afterwards and passivated on 2024-09-12. Uncontrolled re-entry in less than 25 years. Sources: [ESA, Sentinel-1B journeys back to Earth](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-1/Sentinel-1B_journeys_back_to_Earth), [Copernicus, 1B passivated](https://sentinels.copernicus.eu/-/sentinel-1b-successfully-passivated).

### Sentinel-2 (optical)
- Two satellites 180° apart in the same orbit; 7.25 years of life, consumables and batteries for 12 including disposal. Sources: [ESA, satellite description](https://sentinel.esa.int/web/sentinel/missions/sentinel-2/satellite-description), [ESA, Sentinel-2 operations](https://www.esa.int/enabling_support/operations/sentinel-2_operations).
- 123 kg of propellant per satellite. Source: [ESA, Sentinel-2 operations](https://www.esa.int/Our_Activities/Operations/Sentinel-2_operations).
- **For the catalogue:** ground-track maintenance (the image has to fall on the same grid). A sawtooth is expected: pushes of tens of metres every few weeks.
- **Sentinel-2A since 2C took over:** extended operations from March 2025, 36° away from 2B, prolonged until the end of 2026, with a tandem with 2B in early 2026. Sources: Copernicus, [extension](https://dataspace.copernicus.eu/node/2085), [tandem](https://dataspace.copernicus.eu/node/2916), [prolongation](https://dataspace.copernicus.eu/node/3911). Each step is a reconfiguration to be found in the history.

### Sentinel-3 (ocean and land)
- 814.5 km "reference", 98.65°, 10:00 at the descending node, 27 days, frozen-eccentricity orbit (e = 0.001148, argument of perigee 90°). Sources: [Sentinel-3, orbit characteristics](https://sentinel.esa.int/web/sentinel/user-guides/sentinel-3-altimetry/coverage/orbit-characteristics), [CNES, Sentinel-3 satellites](https://cnes.fr/projets/sentinel-3/satellites).
- Eight 1 N hydrazine thrusters for manoeuvres **in and out of plane**. Source: [SentiWiki, S3 mission](https://sentiwiki.copernicus.eu/web/s3-mission).
- **Sentinel-3C:** launched on 2026-09-15 with FLEX on Vega-C (VV30). Sentinel-3C separated first and FLEX an hour later. The plan: FLEX flies first in tandem with 3A and then **3C moves to replace 3A** in that tandem. Sources: [ESA, launch of FLEX and Sentinel-3C](https://www.esa.int/Applications/Observing_the_Earth/FLEX_and_Sentinel-3C_launched), [press release](https://www.esa.int/Newsroom/Press_Releases/FLEX_and_Sentinel-3C_launched).
- **For the catalogue:** the manoeuvres seen in 3C are its orbit acquisition, and more will come: its move to the tandem with FLEX. 3A may move too when it leaves that role. It is a period full of events that can be verified.

### Sentinel-5P (atmosphere)
- 824 km, 13:30 at the ascending node, 82 kg of propellant, at least 7 years of life and consumables for 10. Sources: [ESA, Sentinel-5P facts](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-5P/Facts_and_figures), [ESA, operations](https://www.esa.int/Enabling_Support/Operations/Sentinel-5P_operations).
- It flew in formation with the US satellite Suomi-NPP. According to a CEOS presentation, that formation was to end in the fourth quarter of 2026, with operations assured until the end of 2027. Source: [CEOS AC-VC-22](https://ceos.org/document_management/Virtual_Constellations/AC-VC/Meetings/AC-VC-22/Presentations/AC-VC_3.3_Hummel_V1.pdf).
- **For the analysis:** we measure a drift of its local time of about 13 minutes a year. If the formation ended, it fits a relaxed inclination control. **Hypothesis**, to be checked against the history.

### Sentinel-6 (altimetry, sea level)
- 1,336 km, 66°, 10-day repeat: the reference orbit for sea level since 1992. It is not sun-synchronous on purpose. 1,191 kg with 230 kg of propellant, at least 5.5 years of life. Source: [ESA, Sentinel-6 facts](https://esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-6/Facts_and_figures). **[to verify: CNES gives 1,420 kg per satellite]** ([CNES](https://cnes.fr/index%2Ephp/en/projects/sentinel-6)).
- 6A on 2020-11-21, 6B on 2025-11-17 (16 November in California). Sources: [ESA, launch of 6B](https://www.esa.int/Applications/Observing_the_Earth/Copernicus/Sentinel-6/Sentinel-6B_launched_to_extend_record_of_sea-level_rise), [NASA](https://science.nasa.gov/?p=1124834).
- **For the catalogue:** almost no drag; manoeuvres will be rare and deliberate. 6B is expected to fly some months in tandem with 6A for cross-calibration **[to verify dates]**: look for that tandem, and its end, in the history.

### Landsat 8 and 9 (optical + thermal, USA)
- 705 km, 98.2°, 16 days per satellite and 8 between both; descending node around 10:00–10:12. Design life of 5 years, consumables for 10. Sources: [NASA, Landsat 9](https://science.nasa.gov/mission/landsat-9), [USGS, Landsat 9](https://www.usgs.gov/landsat-missions/landsat-9?page=4).
- USGS names two kinds of manoeuvre explicitly: **"inclination burns"** and **"drag makeup maneuvers"**. Source: [USGS, Landsat acquisitions](https://www.usgs.gov/landsat-missions/landsat-acquisitions).
- **For the catalogue:** the textbook case (the cleanest sawtooth). Inclination burns show in the inclination, not in the altitude: both have to be measured.

### PAZ (radar, Spain)
- 514 km, 97.44°, dawn-dusk (18:00 at the ascending node), 11 days; in the same orbit as TerraSAR-X and TanDEM-X, forming a constellation with them. Life of 5.5 years, 1,200 kg. Sources: [eoPortal, PAZ](https://www.eoportal.org/satellite-missions/paz), [DLR, PAZ](https://www.dlr.de/en/rb/research-operation/missions/earth-observation-science/paz), [Airbus](https://www.airbus.com/sites/g/files/jlcbta136/files/3e049b5f7a5059907cf1e657b4625ea6_Press-Release-SPACE-SYSTEMS-22022018-EN.pdf).
- **For the analysis:** more than 8 years in orbit against 5.5 by design. The lowest of the fleet, so the one that spends most on making up for drag: the best candidate to measure the Δv budget against the design.
- **Idea:** add TerraSAR-X and TanDEM-X to the fleet. They share the orbit with PAZ and would allow a constellation analysis.

## About the "nominal altitude"

The altitude each mission publishes **is not measured like** our `mean_altitude_km` (mean SGP4 semi-major axis minus the equatorial radius). They differ in the kind of elements (osculating or mean), the reference radius, or in being altitudes over the ellipsoid along the orbit.

Never compare nominal and measured altitude as absolute values: compare **variations**, or convert both to the same definition first.
