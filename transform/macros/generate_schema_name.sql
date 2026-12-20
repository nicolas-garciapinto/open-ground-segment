{#
  Por defecto dbt llama a los esquemas "<esquema_del_perfil>_<esquema_del_modelo>" (main_silver).
  Con esto se llaman exactamente como decimos en dbt_project.yml: staging, silver, seeds.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name if custom_schema_name is not none else target.schema }}
{%- endmacro %}
