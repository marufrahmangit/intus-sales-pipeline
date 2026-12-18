-- Overdue tasks are a subset of open tasks, which are a subset of all tasks.
select opportunity_id
from {{ ref('fct_sales_pipeline_health') }}
where overdue_task_count > open_task_count
   or open_task_count > task_count
   or overdue_task_count < 0
