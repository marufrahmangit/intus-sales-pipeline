-- Grain: every source opportunity appears in the mart exactly once.
-- Returns a row (fails) if the counts differ.
select
    (select count(*) from {{ ref('stg_crm__opportunities') }})      as source_rows,
    (select count(*) from {{ ref('fct_sales_pipeline_health') }})   as mart_rows
where (select count(*) from {{ ref('stg_crm__opportunities') }})
   <> (select count(*) from {{ ref('fct_sales_pipeline_health') }})
