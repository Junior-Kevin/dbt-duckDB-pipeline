select
    employee_id,
    valid_from,
    valid_to,
    is_current_version
from {{ ref('hr_scd2') }}
where (is_current_version = 1 and valid_to is not null)
   or (is_current_version = 0 and valid_to is null)
