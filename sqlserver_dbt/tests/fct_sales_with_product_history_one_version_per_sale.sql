select
    sales_sk
from {{ ref('fct_sales_with_product_history') }}
group by sales_sk
having count(product_version_key) <> 1
