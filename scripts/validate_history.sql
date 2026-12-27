-- Validation of the loaded history. Run it after every large load, from the repository root:
--
--     duckdb -readonly data/warehouse.duckdb -f scripts/validate_history.sql
--
-- Each query is one check and returns a short summary. The first column is the check number.
-- These are questions for a person, not pass/fail tests: the thresholds below only keep the output
-- short and are not project rules. Permanent contracts live in transform/tests.
--
-- Only silver, gold and the known events (seeds.known_events) are read.


-- ============================================================================================
-- Coverage
-- ============================================================================================

-- V01 · Does every satellite start at its launch and reach today?
-- Expected: 16 rows. First epoch 0-10 days after launch, last epoch within the last few days,
--           roughly 2-5 observations per day.
-- Otherwise: a late start means the beginning of the history was never requested (see V04);
--            an old last epoch means the incremental load is not reaching that satellite.
with observations as (
    select
        norad_cat_id,
        count(*)       as observations,
        min(epoch_utc) as first_epoch,
        max(epoch_utc) as last_epoch
    from gold_core.fct_orbit_observation
    group by norad_cat_id
)
select
    'V01'                                                                        as check_id,
    satellite.fleet_name,
    satellite.launch_date,
    cast(observations.first_epoch as date)                                       as first_epoch,
    date_diff('day', satellite.launch_date, cast(observations.first_epoch as date)) as days_from_launch,
    cast(observations.last_epoch as date)                                        as last_epoch,
    observations.observations,
    round(observations.observations
        / greatest(1, date_diff('day', observations.first_epoch, observations.last_epoch)), 2) as per_day
from gold_core.dim_satellite as satellite
left join observations
    on observations.norad_cat_id = satellite.norad_cat_id
order by satellite.launch_date;


-- V02 · How large are the gaps between consecutive observations?
-- Expected: 16 rows. Longest gap of a few days (seen in the last 90 days: 109 h for PAZ). Sentinel-3C
--           is known to have one of about 10 days during its orbit acquisition.
-- Otherwise: a gap of weeks is either a real publication outage or a lost request; V04 tells them apart.
select
    'V02'                                                                        as check_id,
    satellite.fleet_name,
    round(median(measurements.delta_t_hours), 1)                                 as median_hours,
    count(*) filter (where measurements.delta_t_hours > 72)                      as gaps_over_3_days,
    round(max(measurements.delta_t_hours) / 24, 1)                               as longest_gap_days,
    cast(arg_max(measurements.previous_epoch_utc, measurements.delta_t_hours) as date) as longest_gap_start
from gold_core.fct_orbit_observation as measurements
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = measurements.norad_cat_id
where measurements.delta_t_hours is not null
group by satellite.fleet_name
order by longest_gap_days desc;


-- V03 · Do the long gaps coincide with orbit acquisition?
-- Expected: most rows with days_from_launch below about 60, and few rows overall.
-- Otherwise: long gaps in the middle of a mission. If several satellites share the same dates it is
--            an outage of the source (or of our requests); if it is one satellite, look at that satellite.
select
    'V03'                                                                        as check_id,
    satellite.fleet_name,
    cast(measurements.previous_epoch_utc as date)                                as gap_start,
    round(measurements.delta_t_hours / 24, 1)                                    as gap_days,
    date_diff('day', satellite.launch_date, cast(measurements.previous_epoch_utc as date)) as days_from_launch
from gold_core.fct_orbit_observation as measurements
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = measurements.norad_cat_id
where measurements.delta_t_hours > 5 * 24
order by measurements.delta_t_hours desc
limit 25;


-- V04 · Is any publication month empty or suspiciously thin?
-- History is requested in one-year chunks of CREATION_DATE. An empty answer raises no error, and the
-- watermark then moves past it for good. Months are compared with that satellite's own median;
-- its first and last months are left out because they are partial.
-- Expected: few rows and none with 0 publications (the full load of December 2026 had a minimum of 19
--           in a month). April 2017 is low for the whole fleet: an outage of the source, not of our load.
-- Otherwise: consecutive months with 0 publications are a lost request: reload them with
--            load_spacetrack.py --norad <id> --since <first day> --until <last day>.
with bounds as (
    select
        norad_cat_id,
        cast(date_trunc('month', min(published_at_utc)) as date) as first_month,
        cast(date_trunc('month', max(published_at_utc)) as date) as last_month
    from silver.orbital_elements
    group by norad_cat_id
),

months as (
    select
        norad_cat_id,
        first_month,
        last_month,
        cast(unnest(generate_series(first_month, last_month, interval 1 month)) as date) as publication_month
    from bounds
),

published as (
    select
        norad_cat_id,
        cast(date_trunc('month', published_at_utc) as date) as publication_month,
        count(*)                                          as publications
    from silver.orbital_elements
    group by 1, 2
),

complete as (
    select
        months.norad_cat_id,
        months.publication_month,
        coalesce(published.publications, 0) as publications
    from months
    left join published
        on published.norad_cat_id = months.norad_cat_id
       and published.publication_month = months.publication_month
    where months.publication_month > months.first_month
      and months.publication_month < months.last_month
),

compared as (
    select
        norad_cat_id,
        publication_month,
        publications,
        median(publications) over (partition by norad_cat_id) as median_month
    from complete
)

select
    'V04'                                       as check_id,
    satellite.fleet_name,
    compared.publication_month,
    compared.publications,
    compared.median_month
from compared
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = compared.norad_cat_id
where compared.publications < 0.3 * compared.median_month
order by compared.publications, satellite.fleet_name, compared.publication_month
limit 40;


-- V05 · Does the 60-second rule that groups republications hold over the whole history?
-- Expected: max_span_s below 60 s (widest seen: 52.6 s, Sentinel-3B) and near_misses (consecutive
--           observations 1-10 minutes apart) at or near 0. V05b lists the widest groups.
-- Otherwise: spans piling up near 60 s mean the limit is cutting real groups; many near misses mean
--            republications that the rule does not catch and that produce false changes.
with observations as (
    select
        norad_cat_id,
        observation_epoch_utc,
        count(*)                                         as versions,
        epoch(max(epoch_utc)) - epoch(min(epoch_utc))    as span_s
    from silver.orbital_elements
    group by norad_cat_id, observation_epoch_utc
),

near_misses as (
    select
        norad_cat_id,
        count(*) as near_misses
    from gold_core.fct_orbit_observation
    where delta_t_hours * 60 < 10
    group by norad_cat_id
)

select
    'V05'                                                                 as check_id,
    satellite.fleet_name,
    count(*)                                                              as observations,
    round(100.0 * count(*) filter (where observations.versions > 1) / count(*), 1) as republished_pct,
    max(observations.versions)                                            as max_versions,
    round(max(observations.span_s), 3)                                    as max_span_s,
    coalesce(max(near_misses.near_misses), 0)                             as near_misses
from observations
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = observations.norad_cat_id
left join near_misses
    on near_misses.norad_cat_id = observations.norad_cat_id
group by satellite.fleet_name
order by max_span_s desc;


-- V05b · Which groups are wider than 30 seconds?
-- Expected: a handful of rows, none close to 60 s.
-- Otherwise: more rows than in the previous run, or spans getting closer to 60 s, mean that the limit
--            (epoch_merge_tolerance_s in dbt_project.yml) has to be reviewed.
select
    'V05b'                                                                as check_id,
    satellite.fleet_name,
    elements.observation_epoch_utc,
    count(*)                                                              as versions,
    round(epoch(max(elements.epoch_utc)) - epoch(min(elements.epoch_utc)), 1) as span_s,
    min(elements.published_at_utc)                                          as first_published,
    max(elements.published_at_utc)                                          as last_published
from silver.orbital_elements as elements
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = elements.norad_cat_id
group by satellite.fleet_name, elements.observation_epoch_utc
having epoch(max(elements.epoch_utc)) - epoch(min(elements.epoch_utc)) > 30
order by span_s desc
limit 40;


-- ============================================================================================
-- Orbital consistency
-- ============================================================================================

-- V06 · Is the altitude stable, and is its offset from the mission sheet the same for twins?
-- The published nominal altitude and ours are different definitions (research/01_fichas_mision.md),
-- so the offset itself means nothing. What matters is that satellites of one mission share it and
-- that it does not move over the years. The first 90 days after launch are left out.
-- Expected: twins within about 1 km of each other; yearly_range_m from tens to a few hundred metres.
--           Exceptions: Sentinel-1B (lowered from 2022), Sentinel-1A (from mid 2026) and any
--           satellite whose orbit acquisition lasted longer than 90 days.
-- Otherwise: a twin with another offset is not in its operational orbit, or carries another
--            object's elements.
with nominal(mission, nominal_km) as (
    values
        ('Sentinel-1', 693.0),
        ('Sentinel-2', 786.0),
        ('Sentinel-3', 814.5),
        ('Sentinel-5P', 824.0),
        ('Sentinel-6', 1336.0),
        ('Landsat', 705.0),
        ('PAZ', 514.0)
),

yearly as (
    select
        satellite.fleet_name,
        satellite.mission,
        year(measurements.epoch_utc)            as epoch_year,
        median(measurements.mean_altitude_km)   as altitude_km
    from gold_core.fct_orbit_observation as measurements
    inner join gold_core.dim_satellite as satellite
        on satellite.norad_cat_id = measurements.norad_cat_id
    where measurements.epoch_utc >= satellite.launch_date + interval 90 day
    group by 1, 2, 3
)

select
    'V06'                                                              as check_id,
    yearly.mission,
    yearly.fleet_name,
    round(median(yearly.altitude_km) - max(nominal.nominal_km), 2)     as offset_km,
    round((max(yearly.altitude_km) - min(yearly.altitude_km)) * 1000)  as yearly_range_m,
    arg_min(yearly.epoch_year, yearly.altitude_km)                     as lowest_year,
    arg_max(yearly.epoch_year, yearly.altitude_km)                     as highest_year
from yearly
left join nominal
    on nominal.mission = yearly.mission
group by yearly.mission, yearly.fleet_name
order by yearly.mission, yearly.fleet_name;


-- V07 · Is the inclination stable except for events?
-- Medians over 10 days remove the noise; largest_step_deg is the biggest change between two of them.
-- Expected: about 98 deg for the sun-synchronous missions (97.4 for PAZ) and 66.04 for Sentinel-6.
--           Range of a few hundredths to a tenth of a degree. Steps after launch or, on Landsat,
--           at its inclination burns.
-- Otherwise: a step of tenths of a degree away from launch is a very large manoeuvre or a wrong object.
with medians as (
    select
        measurements.norad_cat_id,
        satellite.fleet_name,
        time_bucket(interval 10 day, measurements.epoch_utc) as period_start,
        median(measurements.inclination_deg)    as inclination_deg
    from gold_core.fct_orbit_observation as measurements
    inner join gold_core.dim_satellite as satellite
        on satellite.norad_cat_id = measurements.norad_cat_id
    group by 1, 2, 3
),

steps as (
    select
        fleet_name,
        period_start,
        inclination_deg,
        abs(inclination_deg - lag(inclination_deg) over (
            partition by norad_cat_id order by period_start
        )) as step_deg
    from medians
)

select
    'V07'                                                   as check_id,
    fleet_name,
    round(median(inclination_deg), 3)                       as median_deg,
    round(max(inclination_deg) - min(inclination_deg), 4)   as range_deg,
    round(max(step_deg), 4)                                 as largest_step_deg,
    cast(arg_max(period_start, step_deg) as date)           as largest_step_near
from steps
group by fleet_name
order by range_deg desc;


-- V08 · Does the orbital plane rotate as J2 predicts?
-- Measured: sum of the node's changes, unwrapped at 360 deg, over the elapsed time. Theory: first-order
-- J2 rate from each element set's own mean motion, semi-major axis, eccentricity and inclination.
-- Expected: a small and systematic difference: -0.0012 to -0.0015 deg/day in the sun-synchronous
--           missions and about +0.0008 in Sentinel-6 (first-order J2 lacks a term). Close to +0.9856
--           deg/day for the sun-synchronous missions and about -2.077 for Sentinel-6.
--           local_time_drift_min_year near 0 when the local time is controlled; Sentinel-1B clearly
--           away from 0. Empty for Sentinel-6: its orbit is not sun-synchronous.
-- Otherwise: a difference for one satellite points to wrong elements or a long gap; for all of them,
--            to a misread unit (inclination or node).
with elements as (
    select
        norad_cat_id,
        epoch_utc,
        raan_deg,
        -1.5 * 0.00108263 * mean_motion_rev_day * 360
            * pow(6378.137 / (semi_major_axis_km * (1 - eccentricity * eccentricity)), 2)
            * cos(radians(inclination_deg))                                          as j2_deg_day,
        lag(raan_deg)  over (partition by norad_cat_id order by epoch_utc)           as previous_raan_deg,
        lag(epoch_utc) over (partition by norad_cat_id order by epoch_utc)           as previous_epoch_utc
    from gold_core.fct_orbit_observation
),

changes as (
    select
        norad_cat_id,
        j2_deg_day,
        fmod(raan_deg - previous_raan_deg + 540, 360) - 180                          as node_change_deg,
        (epoch(epoch_utc) - epoch(previous_epoch_utc)) / 86400.0                     as elapsed_days
    from elements
    where previous_epoch_utc is not null
),

rates as (
    select
        norad_cat_id,
        sum(node_change_deg) / sum(elapsed_days)                                     as measured_deg_day,
        sum(j2_deg_day * elapsed_days) / sum(elapsed_days)                           as theory_deg_day
    from changes
    group by norad_cat_id
)

select
    'V08'                                                                            as check_id,
    satellite.fleet_name,
    round(rates.measured_deg_day, 4)                                                 as measured_deg_day,
    round(rates.theory_deg_day, 4)                                                   as j2_theory_deg_day,
    round(rates.measured_deg_day - rates.theory_deg_day, 4)                          as difference_deg_day,
    case
        when satellite.mission <> 'Sentinel-6'
            then round((rates.measured_deg_day - 0.985647) * 365.25 * 4, 1)
    end                                                                              as local_time_drift_min_year
from rates
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = rates.norad_cat_id
order by abs(rates.measured_deg_day - rates.theory_deg_day) desc;


-- V09 · Is the eccentricity small, as in every Earth-observation orbit?
-- Expected: medians between 0.0001 and 0.0015 (Sentinel-3 near 0.00115, its frozen orbit).
--           above_0_003 at 0, or only a few just after launch or during a disposal.
-- Otherwise: a high value in the middle of a mission is a bad element set or another object.
select
    'V09'                                                                   as check_id,
    satellite.fleet_name,
    round(median(measurements.eccentricity), 6)                             as median_eccentricity,
    round(max(measurements.eccentricity), 6)                                as max_eccentricity,
    cast(arg_max(measurements.epoch_utc, measurements.eccentricity) as date) as max_on,
    count(*) filter (where measurements.eccentricity > 0.003)               as above_0_003
from gold_core.fct_orbit_observation as measurements
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = measurements.norad_cat_id
group by satellite.fleet_name
order by max_eccentricity desc;


-- V10 · Our semi-major axis against the published one, by publication year.
-- The dbt contract only looks from 2016 on, because older published values carry an offset.
-- Expected: the source has changed its criterion over time. About 4 m of offset in 2013-2014; cut to
--           the metre in 2015-2020 (median 0.5 m, max 1 m); rounded since 2021 (max 0.5 m).
-- Otherwise: a new regime in recent years means the source has changed again: review the dbt contract.
select
    'V10'                                                                                  as check_id,
    year(published_at_utc)                                                                   as publication_year,
    count(*)                                                                               as publications,
    round(median(semi_major_axis_km - semi_major_axis_published_km) * 1000, 2)             as median_difference_m,
    round(max(abs(semi_major_axis_km - semi_major_axis_published_km)) * 1000, 2)           as max_difference_m
from silver.orbital_elements
group by publication_year
order by publication_year;


-- ============================================================================================
-- Known events (transform/seeds/known_events.csv)
-- ============================================================================================

-- V11 · Do the known events show up in the altitude, when they should?
-- The events come from transform/seeds/known_events.csv; one without an end date is read until today.
-- Expected: · Sentinel-1C phasing: changes in both directions and nearly the same altitude at the end.
--           · Sentinel-1A lowering: clearly negative net change, in steps of about 1.7 km.
--           · Sentinel-1B lowering: negative net change of kilometres.
--           · Sentinel-3C and 6B orbit acquisition: large changes, concentrated in the first weeks.
--           · Sentinel-1A inclination_control_end and end_of_operations: they are not altitude events. The first
--             window is open, so it also contains the lowering of 2026; V12 looks at the inclination.
-- Otherwise: a window without large changes means wrong dates, missing data, or an event that public
--            elements do not show. A net change with no large change is drag, not an engine.
select
    'V11'                                                                               as check_id,
    satellite.fleet_name,
    known_events.event_type,
    known_events.start_date,
    count(measurements.gp_id)                                                           as observations,
    round((arg_max(measurements.mean_altitude_km, measurements.epoch_utc)
         - arg_min(measurements.mean_altitude_km, measurements.epoch_utc)) * 1000)      as net_change_m,
    count(*) filter (where measurements.delta_a_m > 100)                                as rises_over_100_m,
    count(*) filter (where measurements.delta_a_m < -100)                               as drops_over_100_m,
    round(arg_max(measurements.delta_a_m, abs(measurements.delta_a_m)))                 as largest_change_m,
    cast(arg_max(measurements.epoch_utc, abs(measurements.delta_a_m)) as date)          as largest_change_on
from seeds.known_events as known_events
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = known_events.norad_cat_id
left join gold_core.fct_orbit_observation as measurements
    on measurements.norad_cat_id = known_events.norad_cat_id
   and measurements.epoch_utc >= known_events.start_date
   and measurements.epoch_utc < coalesce(known_events.end_date + 1, date '2100-01-01')
group by satellite.fleet_name, known_events.event_type, known_events.start_date
order by known_events.start_date;


-- V12 · Sentinel-1A: what is the net trend of the inclination since its control stopped (mid April 2024)?
-- Left free, the inclination swings every half year. Whole years starting on 15 April average that swing
-- out, so the change between two consecutive years is the net trend.
-- Expected: before 2024 the yearly mean barely changes; from 2024 on it falls, by a small amount, and
--           swing_deg (5th to 95th percentile within the year) shows the half-yearly oscillation.
--           Rows stop in April 2026: the satellite was retired two months later.
-- Otherwise: if the years after 2024 look like the ones before, the event is not visible in public elements.
with yearly as (
    select
        year(epoch_utc - interval 3 month - interval 14 day)                          as start_year,
        count(*)                                                                        as observations,
        avg(inclination_deg)                                                            as mean_deg,
        quantile_cont(inclination_deg, 0.95) - quantile_cont(inclination_deg, 0.05)     as swing_deg
    from gold_core.fct_orbit_observation
    where norad_cat_id = 39634
      and epoch_utc >= timestamp '2020-04-15'
      and epoch_utc < timestamp '2026-04-15'
    group by 1
)
select
    'V12'                                                                               as check_id,
    start_year                                                                          as year_from_15_april,
    start_year >= 2024                                                                  as is_free,
    observations,
    round(mean_deg, 5)                                                                  as mean_deg,
    round(mean_deg - lag(mean_deg) over (order by start_year), 5)                       as change_deg,
    round(swing_deg, 5)                                                                 as swing_deg
from yearly
order by start_year;


-- V13 · Sentinel-1B: from when is it really out of control?
-- The radar failed on 2021-12-23, but the satellite was actively lowered until it was passivated on 2024-09-12.
-- Only from that day does it work as negative control.
-- Expected: large drops in the third period; in the fourth, no change of tens of metres in either direction.
-- Otherwise: changes after passivation are bad element sets (see V16), or the date is wrong.
select
    'V13'                                                                               as check_id,
    case
        when epoch_utc < timestamp '2021-12-23' then '1 operations'
        when epoch_utc < timestamp '2022-08-03' then '2 radar failed'
        when epoch_utc < timestamp '2024-09-12' then '3 lowering'
        else '4 passivated'
    end                                                                                 as period,
    count(*)                                                                            as observations,
    count(*) filter (where delta_a_m > 30)                                              as rises_over_30_m,
    count(*) filter (where delta_a_m < -100)                                            as drops_over_100_m,
    round(max(delta_a_m), 1)                                                            as largest_rise_m,
    round(min(delta_a_m), 1)                                                            as largest_drop_m
from gold_core.fct_orbit_observation
where norad_cat_id = 41456
group by period
order by period;


-- ============================================================================================
-- Anomalies
-- ============================================================================================

-- V14 · Which element sets were published before their own epoch?
-- Expected: only Landsat 8, in 2013 (hours ahead) and 2016-2017 (about ten days ahead).
-- Otherwise: another satellite or year means the anomaly is wider than _silver.yml documents.
select
    'V14'                                                       as check_id,
    satellite.fleet_name,
    year(elements.published_at_utc)                               as publication_year,
    count(*)                                                    as publications,
    count(distinct elements.observation_epoch_utc)              as observations,
    round(min(-elements.publication_lag_hours), 1)              as min_hours_ahead,
    round(max(-elements.publication_lag_hours), 1)              as max_hours_ahead
from silver.orbital_elements as elements
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = elements.norad_cat_id
where elements.is_published_before_epoch
group by satellite.fleet_name, publication_year
order by satellite.fleet_name, publication_year
limit 40;


-- V15 · Are there other anomalies of the same family, with another shape?
--   a) published more than 10 days after its epoch;
--   b) epoch earlier than the launch;
--   c) the same six elements under epochs that count as different observations;
--   d) the first version of an observation published after that of a later one, by more than a day.
-- Expected: no rows for b and c; a and d few, and concentrated in a few dates.
-- Otherwise: a or d in bulk are reprocessing campaigns of the source (relevant to replay what was
--            known at a past time); b is another object's data; c are copies with the epoch changed,
--            which create false changes in gold.
with elements as (
    select
        gp_id,
        norad_cat_id,
        epoch_utc,
        observation_epoch_utc,
        published_at_utc,
        publication_lag_hours,
        version_number,
        mean_motion_rev_day,
        eccentricity,
        inclination_deg,
        raan_deg,
        arg_of_perigee_deg,
        mean_anomaly_deg
    from silver.orbital_elements
    where not is_published_before_epoch
),

first_versions as (
    select
        gp_id,
        norad_cat_id,
        epoch_utc,
        published_at_utc,
        min(published_at_utc) over (
            partition by norad_cat_id order by observation_epoch_utc
            rows between 1 following and unbounded following
        ) as earliest_later_publication
    from elements
    where version_number = 1
),

anomalies as (
    select 'a published > 10 days late' as anomaly, norad_cat_id, gp_id, epoch_utc
    from elements
    where publication_lag_hours > 240

    union all

    select 'b epoch before launch', elements.norad_cat_id, elements.gp_id, elements.epoch_utc
    from elements
    inner join gold_core.dim_satellite as satellite
        on satellite.norad_cat_id = elements.norad_cat_id
    where elements.epoch_utc < satellite.launch_date

    union all

    select 'c same elements, other epoch', norad_cat_id, min(gp_id), min(epoch_utc)
    from elements
    group by
        norad_cat_id, mean_motion_rev_day, eccentricity, inclination_deg,
        raan_deg, arg_of_perigee_deg, mean_anomaly_deg
    having count(distinct observation_epoch_utc) > 1

    union all

    select 'd published out of order', norad_cat_id, gp_id, epoch_utc
    from first_versions
    where published_at_utc > earliest_later_publication + interval 1 day
)

select
    'V15'                                       as check_id,
    anomalies.anomaly,
    satellite.fleet_name,
    count(*)                                    as cases,
    cast(min(anomalies.epoch_utc) as date)      as first_epoch,
    cast(max(anomalies.epoch_utc) as date)      as last_epoch,
    min(anomalies.gp_id)                        as example_gp_id
from anomalies
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = anomalies.norad_cat_id
group by anomalies.anomaly, satellite.fleet_name
order by anomalies.anomaly, cases desc
limit 40;


-- V16 · Are there isolated bad element sets (one jump that the next set undoes)?
-- A jump over 100 m that the next observation cancels to within 10 % is not a manoeuvre.
-- Expected: from none to a few per satellite, more in the first weeks after launch.
-- Otherwise: many cases mean that the future catalogue must filter them before looking for manoeuvres.
with changes as (
    select
        satellite.fleet_name,
        measurements.epoch_utc,
        measurements.delta_a_m,
        lead(measurements.delta_a_m) over (
            partition by measurements.norad_cat_id order by measurements.epoch_utc
        ) as next_delta_a_m
    from gold_core.fct_orbit_observation as measurements
    inner join gold_core.dim_satellite as satellite
        on satellite.norad_cat_id = measurements.norad_cat_id
)
select
    'V16'                                                       as check_id,
    fleet_name,
    count(*)                                                    as isolated_jumps,
    round(arg_max(delta_a_m, abs(delta_a_m)))                   as largest_m,
    cast(arg_max(epoch_utc, abs(delta_a_m)) as date)            as largest_on
from changes
where abs(delta_a_m) > 100
  and abs(delta_a_m + next_delta_a_m) < 0.1 * abs(delta_a_m)
group by fleet_name
order by isolated_jumps desc;


-- V17 · Which satellites were published under more than one name?
-- Expected: 100690 as FLEX and then SENTINEL-3C; perhaps provisional names such as "OBJECT A" or "TBA"
--           in the first days of others, and spelling variants of the same name.
-- Otherwise: another mission's name on other dates is a second identity swap: those elements may
--            belong to the other satellite.
with names as (
    select
        norad_cat_id,
        object_name_at_publication          as published_name,
        count(*)                            as publications,
        min(published_at_utc)                 as first_published,
        max(published_at_utc)                 as last_published,
        count(*) over (partition by norad_cat_id) as names_of_satellite
    from silver.orbital_elements
    group by norad_cat_id, object_name_at_publication
)
select
    'V17'                                   as check_id,
    satellite.fleet_name,
    names.published_name,
    names.publications,
    cast(names.first_published as date)     as first_published,
    cast(names.last_published as date)      as last_published
from names
inner join gold_core.dim_satellite as satellite
    on satellite.norad_cat_id = names.norad_cat_id
where names.names_of_satellite > 1
order by satellite.fleet_name, names.first_published
limit 40;


-- ============================================================================================
-- Space weather
-- ============================================================================================

-- V18 · Is space weather complete since 2013, the period of the fleet?
-- Expected: missing_days = 0, about 10 days without F10.7, none without Ap (except perhaps the last),
--           days_without_8_intervals = 0 or 1 (the day in progress), last_day of today or yesterday.
-- Otherwise: a request to the source has lost days. The dbt tests cover it too, except for the last day.
with daily as (
    select day_utc, f107_obs_sfu, ap_daily
    from silver.space_weather_daily
    where day_utc >= date '2013-01-01'
),

intervals as (
    select
        cast(interval_start_utc as date) as day_utc,
        count(kp)                        as intervals_with_kp
    from silver.geomagnetic_activity
    where interval_start_utc >= timestamp '2013-01-01'
    group by 1
)

select
    'V18'                                                                                as check_id,
    count(*)                                                                             as days,
    date_diff('day', min(daily.day_utc), max(daily.day_utc)) + 1 - count(*)              as missing_days,
    count(*) filter (where daily.f107_obs_sfu is null)                                   as days_without_f107,
    count(*) filter (where daily.ap_daily is null)                                       as days_without_ap,
    count(*) filter (where coalesce(intervals.intervals_with_kp, 0) <> 8)                as days_without_8_intervals,
    max(daily.day_utc)                                                                   as last_day
from daily
left join intervals
    on intervals.day_utc = daily.day_utc;


-- V19 · Which days are still provisional?
-- Expected: one block at the end, of about 54 days (measured on 2026-12-26), with
--           definitive_after_first_provisional = 0.
-- Otherwise: a much longer window means GFZ is late in consolidating; provisional days in the middle
--            of the history mean the flag does not mean what we think.
with first_provisional as (
    select min(day_utc) as first_day
    from silver.space_weather_daily
    where not is_kp_definitive
)
select
    'V19'                                                                                as check_id,
    max(first_provisional.first_day)                                                     as first_provisional_day,
    count(*) filter (where not daily.is_kp_definitive)                                   as provisional_days,
    count(*) filter (where daily.is_kp_definitive
                       and daily.day_utc > first_provisional.first_day)                  as definitive_after_first_provisional,
    max(daily.day_utc)                                                                   as last_day
from silver.space_weather_daily as daily
cross join first_provisional;


-- V20 · Are the F10.7 outliers one-day bursts, as a solar flare would leave?
-- F10.7 is measured once a day; a flare at that moment contaminates that day's value. The value is
-- compared with the median of the 27 days around it (one solar rotation).
-- V20 looks at the period of the fleet; V20b, at the whole history.
-- Expected: isolated days, with the previous and next days back near the median. Since 2013 the highest
--           contaminated day is 2024-07-30 (400.7). The values above 500 are all older than 2013.
--           Check the dates against the GOES flare list: these queries cannot confirm a flare.
-- Otherwise: high values several days in a row are real activity; an isolated peak on a date without
--            a flare is an error of the source. In both cases, do not use the raw value to model drag.
with flux as (
    select
        day_utc,
        f107_obs_sfu,
        ap_daily,
        lag(f107_obs_sfu)  over (order by day_utc)                                       as previous_day_sfu,
        lead(f107_obs_sfu) over (order by day_utc)                                       as next_day_sfu,
        median(f107_obs_sfu) over (
            order by day_utc rows between 13 preceding and 13 following
        )                                                                                as median_27d_sfu
    from silver.space_weather_daily
    where day_utc >= date '2013-01-01'
)
select
    'V20'                                               as check_id,
    day_utc,
    f107_obs_sfu,
    previous_day_sfu,
    next_day_sfu,
    round(median_27d_sfu, 1)                            as median_27d_sfu,
    round(f107_obs_sfu / median_27d_sfu, 2)             as ratio,
    ap_daily
from flux
where f107_obs_sfu > 1.5 * median_27d_sfu
order by ratio desc
limit 20;


-- V20b · The same over the whole history (F10.7 starts in 1947), highest values first.
with flux as (
    select
        day_utc,
        f107_obs_sfu,
        ap_daily,
        lag(f107_obs_sfu)  over (order by day_utc)                                       as previous_day_sfu,
        lead(f107_obs_sfu) over (order by day_utc)                                       as next_day_sfu,
        median(f107_obs_sfu) over (
            order by day_utc rows between 13 preceding and 13 following
        )                                                                                as median_27d_sfu
    from silver.space_weather_daily
    where f107_obs_sfu is not null
)
select
    'V20b'                                              as check_id,
    day_utc,
    f107_obs_sfu,
    previous_day_sfu,
    next_day_sfu,
    round(median_27d_sfu, 1)                            as median_27d_sfu,
    round(f107_obs_sfu / median_27d_sfu, 2)             as ratio,
    ap_daily
from flux
where f107_obs_sfu > 1.5 * median_27d_sfu
   or f107_obs_sfu > 500
order by f107_obs_sfu desc
limit 20;


-- V21 · Are observed and adjusted F10.7 the right way round?
-- Observed / adjusted is the inverse square of the Sun-Earth distance: about 1.034 in early January
-- and 0.967 in early July.
-- Expected: min about 0.967 in month 7, max about 1.034 in month 1, outside_range = 0 or nearly.
-- Otherwise: months swapped mean the two columns are swapped; a constant ratio, that one of them is a copy.
with ratios as (
    select
        day_utc,
        f107_obs_sfu / f107_adj_sfu as ratio
    from silver.space_weather_daily
    where day_utc >= date '2013-01-01'
      and f107_obs_sfu is not null
      and f107_adj_sfu > 0
)
select
    'V21'                                                       as check_id,
    count(*)                                                    as days,
    round(min(ratio), 4)                                        as min_ratio,
    month(arg_min(day_utc, ratio))                              as min_in_month,
    round(max(ratio), 4)                                        as max_ratio,
    month(arg_max(day_utc, ratio))                              as max_in_month,
    count(*) filter (where ratio not between 0.96 and 1.04)     as outside_range
from ratios;


-- V22 · Is the daily Ap the mean of its eight ap values?
-- Expected: max_difference of about 0.5 (rounding) and days_over_half = 0 or nearly, in both periods.
-- Otherwise: the 3-hour columns are shifted, or GFZ rounds in another way. The dbt test tolerates 0.5.
with means as (
    select
        cast(interval_start_utc as date) as day_utc,
        avg(ap)                          as mean_ap
    from silver.geomagnetic_activity
    group by 1
    having count(ap) = 8
)
select
    'V22'                                                                        as check_id,
    case when daily.day_utc < date '2013-01-01' then '1932-2012' else 'since 2013' end as period,
    count(*)                                                                     as complete_days,
    round(max(abs(daily.ap_daily - means.mean_ap)), 3)                           as max_difference,
    count(*) filter (where abs(daily.ap_daily - means.mean_ap) > 0.5001)         as days_over_half
from silver.space_weather_daily as daily
inner join means
    on means.day_utc = daily.day_utc
where daily.ap_daily is not null
group by period
order by period;


-- V23 · Does every Kp step always go with the same ap?
-- The conversion is a fixed table of 28 steps (0, 0+, 1-, ... 9).
-- Expected: one row, kp_steps = 28, steps_with_several_ap = 0, max_ap = 400.
-- Otherwise: Kp and ap of different intervals are being paired: columns are shifted.
with steps as (
    select
        round(kp * 3)       as kp_thirds,
        count(distinct ap)  as ap_values,
        max(ap)             as max_ap
    from silver.geomagnetic_activity
    where kp is not null
      and ap is not null
    group by 1
)
select
    'V23'                                       as check_id,
    count(*)                                    as kp_steps,
    count(*) filter (where ap_values > 1)       as steps_with_several_ap,
    max(max_ap)                                 as max_ap
from steps;


-- V24 · Does the Bartels rotation of dim_date, computed from the date, match the one GFZ publishes?
-- Expected: mismatches = 0.
-- Otherwise: dim_date must take the rotation from GFZ.
select
    'V24'                                                                        as check_id,
    count(*)                                                                     as days,
    count(*) filter (
        where daily.bartels_rotation <> calendar.bartels_rotation
           or daily.bartels_day <> calendar.bartels_day
    )                                                                            as mismatches
from silver.space_weather_daily as daily
inner join gold_core.dim_date as calendar
    on calendar.day_utc = daily.day_utc;


-- ============================================================================================
-- Orbits and space weather together
-- ============================================================================================

-- V25 · Does the storm of 11 May 2024 show in the altitude of the lowest satellites?
-- Altitude change per day before, during and after the storm. Rises over 10 m are left out as likely
-- manoeuvres; raised_steps counts them, because the more there are the less the rate can be trusted.
-- active_manoeuvres names the satellites whose engine was at work in those weeks: their rate is not only drag.
-- Expected: the drag rate grows about 3 times between 500 and 830 km and stays high for days; nothing
--           at Sentinel-6 (1338 km).
-- Otherwise: if PAZ shows nothing, look at raised_steps and at the number of observations first.
with periods(period, period_start, period_end) as (
    values
        ('before', timestamp '2024-05-01 00:00:00', timestamp '2024-05-10 12:00:00'),
        ('storm',  timestamp '2024-05-10 12:00:00', timestamp '2024-05-13 12:00:00'),
        ('after',  timestamp '2024-05-15 00:00:00', timestamp '2024-05-25 00:00:00')
),

rates as (
    select
        measurements.norad_cat_id,
        satellite.fleet_name,
        periods.period,
        avg(measurements.mean_altitude_km)                                       as altitude_km,
        sum(measurements.delta_a_m) filter (where measurements.delta_a_m <= 10)
            / (sum(measurements.delta_t_hours) filter (where measurements.delta_a_m <= 10) / 24) as m_per_day,
        count(*) filter (where measurements.delta_a_m > 10)                      as raised_steps
    from gold_core.fct_orbit_observation as measurements
    inner join periods
        on measurements.previous_epoch_utc >= periods.period_start
       and measurements.epoch_utc < periods.period_end
    inner join gold_core.dim_satellite as satellite
        on satellite.norad_cat_id = measurements.norad_cat_id
    group by measurements.norad_cat_id, satellite.fleet_name, periods.period
),

manoeuvring(norad_cat_id, activity) as (
    values
        (41456, 'being lowered'),
        (39634, 'fine orbit control')
)

select
    'V25'                                                               as check_id,
    rates.fleet_name,
    round(avg(altitude_km))                                             as altitude_km,
    round(max(m_per_day) filter (where period = 'before'), 1)           as before_m_day,
    round(max(m_per_day) filter (where period = 'storm'), 1)            as storm_m_day,
    round(max(m_per_day) filter (where period = 'after'), 1)            as after_m_day,
    sum(raised_steps)                                                   as raised_steps,
    max(manoeuvring.activity)                                           as active_manoeuvres
from rates
left join manoeuvring
    on manoeuvring.norad_cat_id = rates.norad_cat_id
group by rates.fleet_name
order by altitude_km;


-- V26 · Is the storm in the space weather data, with its size and time?
-- Expected: five rows. 11 May 2024 with Ap 271 and max Kp 9; Kp already high in the last intervals
--           of 10 May; back to quiet values by 13-14 May.
-- Otherwise: the storm on another day means the dates or the 3-hour intervals are shifted, and V25
--            is comparing the wrong period.
with intervals as (
    select
        cast(interval_start_utc as date)        as day_utc,
        max(kp)                                 as max_kp,
        arg_max(interval_start_utc, kp)         as max_kp_at_utc
    from silver.geomagnetic_activity
    where interval_start_utc >= timestamp '2024-05-09'
      and interval_start_utc < timestamp '2024-05-14'
    group by 1
)
select
    'V26'                       as check_id,
    daily.day_utc,
    daily.ap_daily,
    round(intervals.max_kp, 2)  as max_kp,
    intervals.max_kp_at_utc,
    daily.f107_obs_sfu
from silver.space_weather_daily as daily
inner join intervals
    on intervals.day_utc = daily.day_utc
order by daily.day_utc;
