-- Every column of silver and gold has a definition, and every measure (DOUBLE) has a unit.
-- It also fails for a definition of a column that no longer exists, and for a doc() that arrives unresolved.
-- depends_on: {{ ref('satellite') }}, {{ ref('orbital_elements') }}, {{ ref('space_weather_daily') }}, {{ ref('geomagnetic_activity') }}
-- depends_on: {{ ref('dim_satellite') }}, {{ ref('dim_mission') }}, {{ ref('dim_date') }}
-- depends_on: {{ ref('fct_orbit_observation') }}, {{ ref('fct_space_weather_daily') }}, {{ ref('fct_geomagnetic_activity') }}
-- depends_on: {{ ref('fleet_status') }}
with documented as (
    {{ semantic_column_rows() }}
),

-- only tables that are dbt models: the warehouse may keep older ones
models(schema_name, table_name) as (
    values
    {% for node in graph.get('nodes', {}).values() if is_in_semantic_layer(node) %}
        ({{ sql_text(node.schema) }}, {{ sql_text(node.name) }}),
    {% endfor %}
        (null, null)
),

existing as (
    select existing.schema_name, existing.table_name, existing.column_name, existing.data_type
    from duckdb_columns() as existing
    inner join models
        on models.schema_name = existing.schema_name
       and models.table_name = existing.table_name
    where existing.database_name = current_database()
)

select
    coalesce(existing.schema_name, documented.schema_name) as schema_name,
    coalesce(existing.table_name, documented.table_name)   as table_name,
    coalesce(existing.column_name, documented.column_name) as column_name,
    case
        when existing.column_name is null then 'documented, but the column does not exist'
        when documented.definition is null then 'no definition'
        when contains(documented.definition, '{' || '{') then 'unresolved doc()'
        else 'no unit'
    end                                                    as problem
from existing
full join documented
    on documented.schema_name = existing.schema_name
   and documented.table_name = existing.table_name
   and documented.column_name = existing.column_name
where existing.column_name is null
   or documented.definition is null
   or contains(documented.definition, '{' || '{')
   or (existing.data_type = 'DOUBLE' and documented.unit is null)
