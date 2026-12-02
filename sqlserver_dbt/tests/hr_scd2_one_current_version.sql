select
    employee_id
from {{ ref('hr_scd2') }}
group by employee_id
having sum(case when is_current_version = 1 then 1 else 0 end) <> 1
