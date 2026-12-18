-- mart row count equals source opportunity count
select
    (select count(*) from {{ ref('stg_crm__opportunities') }})      as source_rows,
    (select count(*) from {{ ref('fct_sales_pipeline_health') }})   as mart_rows
where (select count(*) from {{ ref('stg_crm__opportunities') }})
   <> (select count(*) from {{ ref('fct_sales_pipeline_health') }})
