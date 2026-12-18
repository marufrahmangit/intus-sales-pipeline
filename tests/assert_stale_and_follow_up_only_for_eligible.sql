-- Stale and requires_follow_up only apply to eligible opportunities.
select opportunity_id
from {{ ref('fct_sales_pipeline_health') }}
where (is_stale or requires_follow_up)
  and not is_eligible
