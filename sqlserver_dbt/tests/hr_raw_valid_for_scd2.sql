select *
from {{ source('bronze', 'hr_raw') }}
where nullif(ltrim(rtrim(employee_id)), '') is null
   or (
       nullif(ltrim(rtrim(valid_from)), '') is not null
       and valid_from <> '2023-13-45'
       and valid_from like '%[^0-9-]%'
   )
   or (
       nullif(ltrim(rtrim(valid_to)), '') is not null
       and valid_to <> '2023-13-45'
       and valid_to like '%[^0-9-]%'
   )
   or (
       nullif(ltrim(rtrim(birth_date)), '') is not null
       and birth_date <> '2023-13-45'
       and birth_date like '%[^0-9-]%'
   )
   or (
       nullif(ltrim(rtrim(hire_date)), '') is not null
       and hire_date <> '2023-13-45'
       and hire_date like '%[^0-9-]%'
   )
   or (
       nullif(ltrim(rtrim(valid_from)), '') is not null
       and valid_from <> '2023-13-45'
       and try_convert(date, ltrim(rtrim(valid_from))) is null
   )
   or (
       nullif(ltrim(rtrim(valid_to)), '') is not null
       and valid_to <> '2023-13-45'
       and try_convert(date, ltrim(rtrim(valid_to))) is null
   )
