-- requires_follow_up matches its rules and follow_up_reason is set only when needed
select opportunity_id
from {{ ref('fct_sales_pipeline_health') }}
where requires_follow_up <> (
        is_eligible and (is_stale or overdue_task_count > 0 or not has_recent_follow_up)
      )
   or (requires_follow_up and follow_up_reason is null)
   or (not requires_follow_up and follow_up_reason is not null)
