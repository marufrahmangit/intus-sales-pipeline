{#- The date the pipeline is evaluated against, as a SQL date literal.
    Set by the reporting_date var in dbt_project.yml; override at run time with
    dbt build --vars '{reporting_date: "2026-09-01"}' -#}
{% macro reporting_date() -%}
    cast('{{ var("reporting_date") }}' as date)
{%- endmacro %}
