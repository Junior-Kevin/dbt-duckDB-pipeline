WITH base AS (
        SELECT
            order_id, line_number, product_id,
            CAST(quantity AS INT) AS quantity,
            ABS(TRY_CAST(unit_price AS DECIMAL(18,2)))   AS unit_price_kes,
            ABS(TRY_CAST(discount_rate AS DECIMAL(9,4))) AS discount_rate,
            ABS(TRY_CAST(line_total AS DECIMAL(18,2)))   AS line_total_kes
        FROM {{ source('bronze', 'ecommerce_order_lines_raw') }}
        WHERE order_id IS NOT NULL AND product_id IS NOT NULL
    ),
    validated AS (
        SELECT
            *,
            CAST(quantity * unit_price_kes * (1 - discount_rate) AS DECIMAL(18,2)) AS calculated_line_total,
            CAST(quantity * unit_price_kes * discount_rate       AS DECIMAL(18,2)) AS discount_amount_kes,
            CAST(unit_price_kes * (1 - discount_rate)            AS DECIMAL(18,2)) AS unit_price_after_discount_kes,
            LEFT(order_id, 4) AS order_prefix,
            TRY_CAST(RIGHT(order_id, 8) AS INT) AS order_sequence_number,
            CASE WHEN discount_rate = 0    THEN 'No Discount'
                 WHEN discount_rate < 0.05 THEN 'Small Discount (<5%)'
                 WHEN discount_rate < 0.10 THEN 'Standard Discount (5-10%)'
                 WHEN discount_rate < 0.20 THEN 'Large Discount (10-20%)'
                 ELSE 'Heavy Discount (>20%)' END AS discount_tier,
            CASE WHEN quantity <= 0 THEN 'Invalid quantity'
                 WHEN unit_price_kes <= 0 THEN 'Invalid unit price'
                 WHEN discount_rate < 0 OR discount_rate > 1 THEN 'Invalid discount rate'
                 WHEN line_total_kes <= 0 THEN 'Invalid line total'
                 ELSE 'Valid' END AS quality_flag
        FROM base
    ),
    aggregated AS (
        -- Same product appearing twice in one order gets merged
        SELECT
            order_id, product_id,
            ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY MIN(line_number)) AS line_number,
            SUM(quantity) AS quantity,
            AVG(unit_price_kes) AS unit_price_kes,
            AVG(discount_rate)  AS discount_rate,
            SUM(line_total_kes) AS line_total_kes,
            SUM(CAST(quantity * unit_price_kes * discount_rate AS DECIMAL(18,2))) AS discount_amount_kes,
            CAST(SUM(quantity * unit_price_kes * (1 - discount_rate)) / NULLIF(SUM(quantity), 0) AS DECIMAL(18,2)) AS unit_price_after_discount_kes,
            SUM(calculated_line_total) AS calculated_line_total,
            MAX(order_prefix) AS order_prefix,
            MAX(order_sequence_number) AS order_sequence_number,
            CASE WHEN COUNT(DISTINCT discount_tier) = 1 THEN MAX(discount_tier)
                 ELSE 'Mixed Discount Tiers' END AS discount_tier
        FROM validated
        WHERE quality_flag = 'Valid'
        GROUP BY order_id, product_id
    )
    SELECT
        ROW_NUMBER() OVER (ORDER BY order_id, line_number) AS order_line_key,
        CAST(order_id   AS NVARCHAR(50)) AS order_id,
        line_number,
        CAST(product_id AS NVARCHAR(50)) AS product_id,
        quantity, unit_price_kes, discount_rate,
        unit_price_after_discount_kes, discount_amount_kes, line_total_kes,
        calculated_line_total,
        CAST(discount_tier AS VARCHAR(30)) AS discount_tier,
        CAST(order_prefix  AS VARCHAR(10)) AS order_prefix,
        order_sequence_number,
        GETDATE() AS etl_load_date,
        CAST('bronze.ecommerce_order_lines_raw' AS NVARCHAR(100)) AS etl_source

    FROM aggregated;
