with sequenced as (
    select
        employee_id,
        valid_from,
        valid_to,
        lead(valid_from) over (
            partition by employee_id
            order by valid_from
        ) as next_valid_from
    from {{ ref('hr_scd2') }}
)
select
    employee_id,
    valid_from,
    valid_to,
    next_valid_from
from sequenced
where next_valid_from is not null
  and (valid_to is null or valid_to >= next_valid_from)
