{{ config(
    post_hook=[
        "CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_product_bridge_product_id] ON {{ this }} ([product_id])"
    ]
) }}

SELECT CONVERT(INT, ROW_NUMBER() OVER (ORDER BY product_id)) AS product_key, product_id

        FROM (SELECT DISTINCT product_id FROM {{ ref('products') }} WHERE product_id IS NOT NULL) p;
