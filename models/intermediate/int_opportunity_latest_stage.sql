-- One row per opportunity that has stage history: its latest stage and pipeline category.
-- Ties on changed_at are broken by the higher stage_event_id (the later-recorded event).

with stage_history as (
    select * from {{ ref('stg_crm__opportunity_stage_history') }}
),

ranked as (
    select
        opportunity_id,
        stage_name,
        changed_at,
        stage_event_id,
        row_number() over (
            partition by opportunity_id
            order by changed_at desc, stage_event_id desc
        ) as stage_rank
    from stage_history
)

select
    opportunity_id,
    stage_name                                  as latest_stage,
    changed_at                                  as latest_stage_changed_at,
    case
        when stage_name in ('New', 'Qualified', 'Proposal', 'Negotiation') then 'active'
        when stage_name = 'On Hold'     then 'on_hold'
        when stage_name = 'Closed Won'  then 'won'
        when stage_name = 'Closed Lost' then 'lost'
        else 'unknown'
    end                                         as pipeline_category
from ranked
where stage_rank = 1
