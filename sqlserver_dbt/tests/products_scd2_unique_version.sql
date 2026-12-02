select
    product_id,
    valid_from
from {{ ref('products_scd2') }}
group by product_id, valid_from
having count(*) > 1
