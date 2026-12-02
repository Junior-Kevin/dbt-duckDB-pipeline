WITH base AS (
        SELECT promotion_id, product_id
        FROM {{ source('bronze', 'promotion_products_raw') }}
        WHERE promotion_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            promotion_id, product_id,
            CONCAT(promotion_id, '_', product_id) AS promotion_product_key,
            CAST(CASE
                WHEN product_id IS NULL OR product_id = '' THEN 'Missing product - Invalid'
                WHEN product_id LIKE '%NULL%' THEN 'NULL value - Invalid'
                ELSE 'Valid' END AS VARCHAR(50)) AS quality_flag,
            CAST(CASE
                WHEN product_id IS NULL OR product_id = '' THEN 'Invalid record (no product)'
                ELSE 'Valid product promotion link' END AS VARCHAR(50)) AS record_type,
            GETDATE() AS etl_load_date,
            CAST('bronze.promotion_products_raw' AS NVARCHAR(100)) AS etl_source
        FROM base
    )
    SELECT
        CAST(promotion_product_key AS NVARCHAR(100)) AS promotion_product_key,
        CAST(promotion_id AS NVARCHAR(50)) AS promotion_id,
        CAST(product_id   AS NVARCHAR(50)) AS product_id,
        record_type, quality_flag, etl_load_date, etl_source

    FROM cleaned
    WHERE product_id IS NOT NULL AND product_id != 'NULL';
