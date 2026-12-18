{% macro reporting_date() -%}
    cast('{{ var("reporting_date") }}' as date)
{%- endmacro %}
