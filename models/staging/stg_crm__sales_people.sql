-- One row per sales employee.
with source as (
    select * from {{ ref('src_sales_people') }}
)

select
    trim(employee_id)                                       as employee_id,
    trim(employee_name)                                     as employee_name,
    trim(role)                                              as role,
    trim(team_lead)                                         as team_lead,
    coalesce(lower(trim(is_active)) = 'true', false)        as is_active
from source
