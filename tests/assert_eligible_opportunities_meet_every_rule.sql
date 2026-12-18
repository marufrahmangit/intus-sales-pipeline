-- An eligible opportunity must pass every eligibility rule,
-- and an ineligible one must have a reason.
select opportunity_id
from {{ ref('fct_sales_pipeline_health') }}
where
    (is_eligible and (
        is_test_record
        or not owner_exists
        or not owner_is_active
        or owner_role not in ('Sales Representative', 'Sales Manager')
        or pipeline_category <> 'active'
    ))
    or (not is_eligible and ineligibility_reason is null)
