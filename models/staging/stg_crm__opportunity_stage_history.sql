-- One row per stage change event for an opportunity.
with source as (
    select * from {{ ref('src_opportunity_stage_history') }}
)

select
    cast(trim(stage_event_id) as integer)                   as stage_event_id,
    trim(opportunity_id)                                    as opportunity_id,
    trim(stage_name)                                        as stage_name,
    cast(nullif(trim(changed_at), '') as timestamp)         as changed_at
from source
