select
    product_id
from {{ ref('products_scd2') }}
group by product_id
having sum(case when is_current_version = 1 then 1 else 0 end) <> 1
