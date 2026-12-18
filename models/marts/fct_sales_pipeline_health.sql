-- Sales pipeline health: one row per opportunity.
-- Joins the opportunity to its owner, latest stage and task summary, then applies
-- the eligibility, stale and follow-up rules as of the reporting date.

with opportunities as (
    select * from {{ ref('stg_crm__opportunities') }}
),

sales_people as (
    select * from {{ ref('stg_crm__sales_people') }}
),

latest_stage as (
    select * from {{ ref('int_opportunity_latest_stage') }}
),

task_summary as (
    select * from {{ ref('int_opportunity_task_summary') }}
),

joined as (
    select
        o.opportunity_id,
        o.opportunity_name,
        o.owner_id,
        sp.employee_name                                        as owner_name,
        sp.role                                                 as owner_role,
        coalesce(sp.is_active, false)                           as owner_is_active,
        sp.employee_id is not null                              as owner_exists,
        sp.team_lead,
        o.amount,
        o.amount is null                                        as is_amount_missing,
        o.created_at,
        cast(o.created_at as date)                              as created_date,
        o.is_test_record,
        ls.latest_stage,
        coalesce(ls.pipeline_category, 'unknown')               as pipeline_category,
        ls.latest_stage_changed_at,
        {{ dbt.datediff("cast(ls.latest_stage_changed_at as date)", reporting_date(), "day") }}
                                                                as days_in_current_stage,
        coalesce(ts.task_count, 0)                              as task_count,
        coalesce(ts.open_task_count, 0)                         as open_task_count,
        coalesce(ts.overdue_task_count, 0)                      as overdue_task_count,
        ts.latest_task_activity_at,
        {{ dbt.datediff("cast(ts.latest_task_activity_at as date)", reporting_date(), "day") }}
                                                                as days_since_last_task_activity
    from opportunities as o
    left join sales_people as sp
        on o.owner_id = sp.employee_id
    left join latest_stage as ls
        on o.opportunity_id = ls.opportunity_id
    left join task_summary as ts
        on o.opportunity_id = ts.opportunity_id
),

eligibility as (
    select
        *,
        -- First rule that fails, in the order the brief lists them. NULL when eligible.
        case
            when is_test_record                         then 'Test record'
            when not owner_exists                       then 'Owner not found'
            when not owner_is_active                    then 'Inactive owner'
            when owner_role not in ('Sales Representative', 'Sales Manager')
                                                        then 'Owner role not eligible'
            when pipeline_category <> 'active'          then 'Pipeline category: ' || pipeline_category
        end                                                     as ineligibility_reason
    from joined
),

flags as (
    select
        *,
        ineligibility_reason is null                            as is_eligible,
        ineligibility_reason is null
            and days_in_current_stage > 14                      as is_stale,
        coalesce(days_since_last_task_activity <= 14, false)    as has_recent_follow_up
    from eligibility
),

follow_up as (
    select
        *,
        is_eligible and (
            is_stale
            or overdue_task_count > 0
            or not has_recent_follow_up
        )                                                       as requires_follow_up
    from flags
)

select
    -- Opportunity
    opportunity_id,
    opportunity_name,
    amount,
    is_amount_missing,
    created_at,
    created_date,
    is_test_record,

    -- Owner
    owner_id,
    owner_name,
    owner_role,
    owner_is_active,
    owner_exists,
    team_lead,

    -- Stage
    latest_stage,
    pipeline_category,
    latest_stage_changed_at,
    days_in_current_stage,

    -- Tasks
    task_count,
    open_task_count,
    overdue_task_count,
    latest_task_activity_at,
    days_since_last_task_activity,

    -- Business flags
    is_eligible,
    ineligibility_reason,
    is_stale,
    has_recent_follow_up,
    requires_follow_up,
    case
        -- Each part is NULL when its condition is false ('; ' || NULL is NULL),
        -- so only the reasons that apply are kept. substring drops the leading '; '.
        when requires_follow_up then substring(
            coalesce('; ' || case when is_stale
                then 'Stale in stage (' || cast(days_in_current_stage as varchar) || ' days)' end, '')
            || coalesce('; ' || case when overdue_task_count > 0
                then cast(overdue_task_count as varchar) || ' overdue task(s)' end, '')
            || coalesce('; ' || case when not has_recent_follow_up
                then 'No recent follow-up' end, '')
            from 3)
    end                                                         as follow_up_reason,

    {{ reporting_date() }}                                      as reporting_date
from follow_up
