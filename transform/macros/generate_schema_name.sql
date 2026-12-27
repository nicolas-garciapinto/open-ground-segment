{#
  By default dbt names schemas "<profile schema>_<model schema>" (main_silver).
  With this, they are called exactly what dbt_project.yml says: staging, silver, seeds.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name if custom_schema_name is not none else target.schema }}
{%- endmacro %}
