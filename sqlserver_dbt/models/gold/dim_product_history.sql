select
    convert(
        varchar(64),
        hashbytes(
            'SHA2_256',
            concat(product_id, '|', convert(char(10), valid_from, 23))
        ),
        2
    ) as product_version_key,
    product_id,
    product_name,
    pack_size,
    brand,
    category,
    subcategory,
    supplier_id,
    unit_cost_kes,
    retail_price_kes,
    margin_percentage,
    margin_band,
    introduction_date,
    valid_from,
    valid_to,
    discontinued_date,
    is_active,
    is_current_version
from {{ ref('products_scd2') }}
