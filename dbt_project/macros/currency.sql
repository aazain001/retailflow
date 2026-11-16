{% macro round_amount(column_name) %}
    round({{ column_name }}, 2)
{% endmacro %}
