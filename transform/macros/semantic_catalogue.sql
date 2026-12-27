{#
  The semantic layer, readable with SQL. It is declared in the .yml files (doc blocks for the meaning, meta.unit for
  the unit, relationships tests for the joins); dbt only carries the first one to DuckDB, as comments.
  At the end of every run, dbt_project.yml calls these macros to write the rest from the dbt graph:
    gold_core.semantic_column          one row per column of silver and gold: definition and unit
    gold_core.semantic_relationship    one row per declared join, the same ones that are tested
  They are not models because a model cannot see the whole graph with its dependencies in order.
  dbt resolves doc() before the graph is available, so definitions arrive as plain text;
  tests/assert_columns_are_documented.sql fails if one does not.
#}

{% macro is_in_semantic_layer(node) %}
    {% do return(node.resource_type == 'model' and (node.schema == 'silver' or node.schema.startswith('gold_'))) %}
{% endmacro %}


{% macro sql_text(value) %}
    {%- if value -%} '{{ value | trim | replace("'", "''") }}' {%- else -%} cast(null as varchar) {%- endif -%}
{% endmacro %}


{# One row per documented column. Usable as a subquery. #}
{% macro semantic_column_rows() %}
select * from (values
{%- for node in graph.get('nodes', {}).values() | sort(attribute='unique_id') if is_in_semantic_layer(node) %}
    {%- for column in node.columns.values() %}
    ({{ sql_text(node.schema) }}, {{ sql_text(node.name) }}, {{ sql_text(column.name) }}, {{ sql_text(column.description) }}, {{ sql_text(column.meta.get('unit')) }}),
    {%- endfor %}
{%- endfor %}
    (null, null, null, null, null)
) as columns(schema_name, table_name, column_name, definition, unit)
where column_name is not null
{% endmacro %}


{# One row per relationships test between two models of the layer. Usable as a subquery. #}
{% macro semantic_relationship_rows() %}
select * from (values
{%- for test in graph.get('nodes', {}).values() | sort(attribute='unique_id')
        if test.resource_type == 'test' and test.test_metadata and test.test_metadata.name == 'relationships' %}
    {%- set source = graph.nodes[test.attached_node] %}
    {%- set target = graph.nodes[test.depends_on.nodes | reject('equalto', test.attached_node) | first] %}
    {%- if is_in_semantic_layer(source) and is_in_semantic_layer(target) %}
    ({{ sql_text(source.schema) }}, {{ sql_text(source.name) }}, {{ sql_text(test.column_name) }}, {{ sql_text(target.schema) }}, {{ sql_text(target.name) }}, {{ sql_text(test.test_metadata.kwargs.field) }}),
    {%- endif %}
{%- endfor %}
    (null, null, null, null, null, null)
) as relationships(from_schema, from_table, from_column, to_schema, to_table, to_column)
where from_column is not null
{% endmacro %}


{% macro create_semantic_column() %}
{% if execute %}
create schema if not exists gold_core;
create or replace table gold_core.semantic_column as
{{ semantic_column_rows() }};
comment on table gold_core.semantic_column is 'Semantic layer: definition and unit of every column of silver and gold.';
{% endif %}
{% endmacro %}


{% macro create_semantic_relationship() %}
{% if execute %}
create schema if not exists gold_core;
create or replace table gold_core.semantic_relationship as
{{ semantic_relationship_rows() }};
comment on table gold_core.semantic_relationship is 'Semantic layer: the joins between tables of silver and gold, each one checked by a dbt test.';
{% endif %}
{% endmacro %}
