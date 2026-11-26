{# Use the model's configured schema exactly as written (STAGING,
   INTERMEDIATE, MARTS) instead of dbt's default of prefixing it with
   the target schema (which would create DEV_STAGING, DEV_MARTS, ...).
   The Streamlit dashboard queries MARTS.* directly, so the marts must
   land in the MARTS schema. #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}