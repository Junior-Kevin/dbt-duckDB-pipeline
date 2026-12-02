select
    convert(
        varchar(64),
        hashbytes(
            'SHA2_256',
            concat(employee_id, '|', convert(char(10), valid_from, 23))
        ),
        2
    ) as employee_version_key,
    employee_id,
    first_name,
    last_name,
    full_name,
    display_name,
    generated_email,
    gender,
    gender_category,
    department,
    department_category,
    job_title,
    job_level,
    is_manager,
    store_id,
    shift_pattern,
    birth_date,
    hire_date,
    salary,
    salary_band,
    valid_from,
    valid_to,
    is_current_version
from {{ ref('hr_scd2') }}
