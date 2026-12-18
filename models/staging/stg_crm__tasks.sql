-- One row per CRM task. Empty opportunity_id values become NULL (orphan tasks).
with source as (
    select * from {{ ref('src_crm_tasks') }}
)

select
    trim(task_id)                                           as task_id,
    nullif(trim(opportunity_id), '')                        as opportunity_id,
    trim(task_status)                                       as task_status,
    cast(nullif(trim(created_at), '') as timestamp)         as created_at,
    cast(nullif(trim(due_date), '') as date)                as due_date,
    cast(nullif(trim(completed_at), '') as timestamp)       as completed_at
from source
