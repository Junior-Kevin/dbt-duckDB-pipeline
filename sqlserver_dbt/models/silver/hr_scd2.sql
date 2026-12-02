with parsed as (
    select
        nullif(ltrim(rtrim(employee_id)), '') as employee_id,
        first_name,
        last_name,
        gender,
        department,
        job_title as source_job_title,
        case
            when store_id is null then 'HQ'
            else substring(store_id, 1, 9)
        end as store_id,
        shift_pattern,
        try_convert(
            date,
            case
                when valid_from = '2023-13-45' or valid_from like '%[^0-9-]%' then null
                else nullif(ltrim(rtrim(valid_from)), '')
            end
        ) as valid_from,
        try_convert(
            date,
            case
                when valid_to = '2023-13-45' or valid_to like '%[^0-9-]%' then null
                else nullif(ltrim(rtrim(valid_to)), '')
            end
        ) as valid_to,
        try_convert(
            date,
            case
                when birth_date = '2023-13-45' or birth_date like '%[^0-9-]%' then null
                else nullif(ltrim(rtrim(birth_date)), '')
            end
        ) as birth_date,
        try_convert(
            date,
            case
                when hire_date = '2023-13-45' or hire_date like '%[^0-9-]%' then null
                else nullif(ltrim(rtrim(hire_date)), '')
            end
        ) as hire_date,
        try_convert(int, salary) as salary_clean
    from {{ source('bronze', 'hr_raw') }}
    where employee_id not like '%DUP'
),
versioned as (
    select
        *,
        cast(
            coalesce(
                dateadd(
                    day,
                    1,
                    lag(valid_to) over (
                        partition by employee_id
                        order by valid_from, valid_to
                    )
                ),
                valid_from
            ) as date
        ) as effective_valid_from
    from parsed
),
normalized as (
    select
        *,
        cast(
            case
                when source_job_title is null and department = 'Finance' then 'Finance Analyst'
                when source_job_title is null and department = 'HR' then 'HR Officer'
                when source_job_title is null and department = 'IT' then 'Support'
                when source_job_title is null and department = 'Marketing' then 'Brand Officer'
                when source_job_title is null and department = 'Sales' then 'Promoter'
                when source_job_title is null and department = 'Store Operations' then 'Cashier'
                when source_job_title is null and department = 'Supply Chain' then 'Procurement Officer'
                when source_job_title is null and department = 'Warehouse' then 'Stock Keeper'
                else source_job_title
            end as nvarchar(100)
        ) as job_title
    from versioned
)
select
    cast(employee_id as nvarchar(50)) as employee_id,
    cast(first_name as nvarchar(100)) as first_name,
    cast(last_name as nvarchar(100)) as last_name,
    cast(gender as varchar(20)) as gender,
    cast(department as nvarchar(100)) as department,
    job_title,
    cast(store_id as nvarchar(50)) as store_id,
    cast(shift_pattern as nvarchar(50)) as shift_pattern,
    effective_valid_from as valid_from,
    valid_to,
    birth_date,
    hire_date,
    coalesce(salary_clean, 0) as salary,
    case
        when valid_to is null then cast(1 as bit)
        else cast(0 as bit)
    end as is_current_version,
    concat(coalesce(first_name, ''), ' ', coalesce(last_name, '')) as full_name,
    left(coalesce(first_name, 'N'), 1) + '. ' + coalesce(last_name, 'Unknown') as display_name,
    lower(concat(coalesce(first_name, 'unknown'), '.', coalesce(last_name, 'unknown'), '@company.com')) as generated_email,
    case
        when coalesce(salary_clean, 0) < 30000 then 'Entry Level (<30K)'
        when coalesce(salary_clean, 0) < 45000 then 'Junior (30-45K)'
        when coalesce(salary_clean, 0) < 60000 then 'Mid (45-60K)'
        when coalesce(salary_clean, 0) < 80000 then 'Senior (60-80K)'
        when coalesce(salary_clean, 0) < 100000 then 'Lead (80-100K)'
        else 'Executive (100K+)'
    end as salary_band,
    case
        when department in ('Sales', 'Marketing', 'Brand') then 'Revenue'
        when department in ('HR', 'Finance', 'IT', 'Legal') then 'Corporate'
        when department in ('Warehouse', 'Logistics', 'Operations') then 'Operations'
        when department in ('Customer Care', 'Support') then 'Customer Service'
        else coalesce(department, 'Other')
    end as department_category,
    case
        when job_title like '%Manager%' or job_title like '%Director%' then 'Management'
        when job_title like '%Senior%' or job_title like '%Lead%' then 'Senior'
        when job_title like '%Assistant%' or job_title like '%Junior%' then 'Junior'
        when job_title like '%Intern%' then 'Intern'
        else coalesce(job_title, 'Staff')
    end as job_level,
    case
        when job_title like '%Manager%'
          or job_title like '%Director%'
          or job_title like '%Supervisor%'
          or job_title like '%Lead%'
        then cast(1 as bit)
        else cast(0 as bit)
    end as is_manager,
    case
        when gender in ('Male', 'M') then 'Male'
        when gender in ('Female', 'F') then 'Female'
        else 'Other/Not Specified'
    end as gender_category
from normalized
