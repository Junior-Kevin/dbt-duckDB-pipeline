WITH base AS (
        SELECT
            REPLACE(TRIM(transaction_id), ' ', '') AS transaction_id,
            line_number,
            CASE WHEN product_id LIKE '%DUP'
                 THEN SUBSTRING(product_id, 1, CHARINDEX('D', product_id, 5) - 2)
                 ELSE product_id END AS product_id,
            ABS(CAST(quantity AS INT)) AS quantity,
            CAST(ABS(TRY_CAST(unit_price AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS unit_price_kes,
            CAST(ABS(TRY_CAST(discount_rate AS DECIMAL(9,4))) AS DECIMAL(9,4)) AS discount_rate,
            -- Campaign tag embedded in line_total like "CMP1234,5000"
            CASE WHEN line_total LIKE 'CMP%' THEN LEFT(line_total, 8) ELSE '' END AS campaign,
            CAST(ABS(TRY_CAST(CASE
                WHEN TRIM(REPLACE(line_total, ',', '')) LIKE 'CMP%'
                THEN SUBSTRING(TRIM(REPLACE(line_total, ',', '')), 9, 20)
                ELSE TRIM(REPLACE(line_total, ',', ''))
            END AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS line_total
        FROM {{ source('bronze', 'pos_line_items_raw') }}
        WHERE transaction_id IS NOT NULL
          AND transaction_id != ''
          AND product_id IS NOT NULL
    ),
    validated AS (
        SELECT
            *,
            CAST(quantity * unit_price_kes * (1 - discount_rate) AS DECIMAL(18,2)) AS calculated_line_total,
            CAST(quantity * unit_price_kes * discount_rate       AS DECIMAL(18,2)) AS discount_amount_kes,
            CAST(unit_price_kes * (1 - discount_rate)            AS DECIMAL(18,2)) AS effective_unit_price_kes,
            CASE WHEN discount_rate = 0    THEN 'No Discount'
                 WHEN discount_rate < 0.05 THEN 'Small Discount (<5%)'
                 WHEN discount_rate < 0.10 THEN 'Standard Discount (5-10%)'
                 WHEN discount_rate < 0.20 THEN 'Large Discount (10-20%)'
                 ELSE 'Heavy Discount (>20%)' END AS discount_tier,
            CASE WHEN line_total >= 500000 THEN 'Premium Line (500K+ KES)'
                 WHEN line_total >= 100000 THEN 'High Value Line (100K-500K)'
                 WHEN line_total >= 50000  THEN 'Medium Value Line (50K-100K)'
                 WHEN line_total >= 10000  THEN 'Low Value Line (10K-50K)'
                 ELSE 'Small Item (<10K KES)' END AS line_value_tier,
            CASE WHEN transaction_id LIKE 'TXN-%' THEN 'POS'
                 WHEN transaction_id LIKE '%-%'   THEN LEFT(transaction_id, CHARINDEX('-', transaction_id) - 1)
                 ELSE 'Unknown' END AS transaction_source,
            CASE WHEN quantity <= 0 THEN 'Invalid quantity'
                 WHEN unit_price_kes <= 0 THEN 'Invalid unit price'
                 WHEN discount_rate < 0 OR discount_rate > 1 THEN 'Invalid discount rate'
                 WHEN line_total <= 0 THEN 'Invalid line total'
                 WHEN ABS(CAST(quantity * unit_price_kes * (1 - discount_rate) AS DECIMAL(18,2)) - line_total) > 0.01 THEN 'Line total mismatch'
                 WHEN transaction_id LIKE '% %' OR transaction_id = '' THEN 'Malformed transaction ID'
                 ELSE 'Valid' END AS quality_flag
        FROM base
    ),
    aggregated AS (
        SELECT
            transaction_id, product_id,
            MIN(line_number) AS line_number,
            SUM(quantity) AS quantity,
            CAST(AVG(unit_price_kes) AS DECIMAL(18,2)) AS unit_price_kes,
            CAST(AVG(discount_rate)  AS DECIMAL(9,4))  AS discount_rate,
            SUM(line_total) AS line_total,
            SUM(CAST(quantity * unit_price_kes * discount_rate AS DECIMAL(18,2))) AS discount_amount_kes,
            CAST(SUM(quantity * unit_price_kes * (1 - discount_rate)) / NULLIF(SUM(quantity), 0) AS DECIMAL(18,2)) AS effective_unit_price_kes,
            CASE
                WHEN COUNT(DISTINCT CASE
                    WHEN discount_rate = 0 THEN 'No Discount'
                    WHEN discount_rate < 0.05 THEN 'Small Discount (<5%)'
                    WHEN discount_rate < 0.10 THEN 'Standard Discount (5-10%)'
                    WHEN discount_rate < 0.20 THEN 'Large Discount (10-20%)'
                    ELSE 'Heavy Discount (>20%)' END) = 1
                THEN MAX(CASE
                    WHEN discount_rate = 0 THEN 'No Discount'
                    WHEN discount_rate < 0.05 THEN 'Small Discount (<5%)'
                    WHEN discount_rate < 0.10 THEN 'Standard Discount (5-10%)'
                    WHEN discount_rate < 0.20 THEN 'Large Discount (10-20%)'
                    ELSE 'Heavy Discount (>20%)' END)
                ELSE 'Mixed Discount Tiers' END AS discount_tier,
            CASE
                WHEN SUM(line_total) >= 500000 THEN 'Premium Line (500K+ KES)'
                WHEN SUM(line_total) >= 100000 THEN 'High Value Line (100K-500K)'
                WHEN SUM(line_total) >= 50000  THEN 'Medium Value Line (50K-100K)'
                WHEN SUM(line_total) >= 10000  THEN 'Low Value Line (10K-50K)'
                ELSE 'Small Item (<10K KES)' END AS line_value_tier,
            MAX(transaction_source) AS transaction_source
        FROM validated
        WHERE quality_flag = 'Valid'
        GROUP BY transaction_id, product_id
    )
    SELECT
        ROW_NUMBER() OVER (ORDER BY transaction_id, line_number) AS pos_line_key,
        CAST(transaction_id AS NVARCHAR(50)) AS transaction_id,
        line_number,
        CAST(product_id AS NVARCHAR(50)) AS product_id,
        quantity, unit_price_kes, discount_rate,
        effective_unit_price_kes, discount_amount_kes, line_total,
        CAST(discount_tier AS VARCHAR(30)) AS discount_tier,
        CAST(line_value_tier AS VARCHAR(30)) AS line_value_tier,
        CAST(transaction_source AS VARCHAR(30)) AS transaction_source,
        GETDATE() AS etl_load_date,
        CAST('bronze.pos_line_items_raw' AS NVARCHAR(100)) AS etl_source

    FROM aggregated;
