select
    employee_id,
    valid_from
from {{ ref('hr_scd2') }}
group by employee_id, valid_from
having count(*) > 1
