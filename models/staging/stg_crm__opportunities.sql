-- One row per CRM opportunity. Types and trims the raw text columns.
with source as (
    select * from {{ ref('src_crm_opportunities') }}
)

select
    trim(opportunity_id)                                    as opportunity_id,
    trim(opportunity_name)                                  as opportunity_name,
    nullif(trim(owner_id), '')                              as owner_id,
    cast(nullif(trim(amount), '') as decimal(18, 2))        as amount,
    cast(nullif(trim(created_at), '') as timestamp)         as created_at,
    coalesce(lower(trim(is_test_record)) = 'true', false)   as is_test_record
from source
