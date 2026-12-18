-- One row per opportunity that has tasks: open/overdue counts and latest task activity.
-- Tasks without an opportunity_id (orphans) are excluded.

with tasks as (
    select * from {{ ref('stg_crm__tasks') }}
    where opportunity_id is not null
),

task_flags as (
    select
        opportunity_id,
        created_at,
        completed_at,
        task_status = 'Completed'                                   as is_completed,
        task_status <> 'Completed'                                  as is_open,
        task_status <> 'Completed'
            and due_date is not null
            and due_date < {{ reporting_date() }}                   as is_overdue
    from tasks
),

summary as (
    select
        opportunity_id,
        cast(count(*) as integer)                                   as task_count,
        cast(sum(case when is_open then 1 else 0 end) as integer)   as open_task_count,
        cast(sum(case when is_overdue then 1 else 0 end) as integer) as overdue_task_count,
        max(case when is_completed then completed_at end)           as latest_task_completed_at,
        max(created_at)                                             as latest_task_created_at
    from task_flags
    group by opportunity_id
)

select
    opportunity_id,
    task_count,
    open_task_count,
    overdue_task_count,
    latest_task_completed_at,
    latest_task_created_at,
    -- Business rule: use the latest completion; if no task was ever completed,
    -- fall back to the latest task creation.
    coalesce(latest_task_completed_at, latest_task_created_at)      as latest_task_activity_at
from summary
