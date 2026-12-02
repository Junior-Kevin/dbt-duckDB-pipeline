WITH base AS (
        SELECT
            po_number, line_number,
            CASE WHEN product_id LIKE '%DUP'
                 THEN LEFT(product_id, CHARINDEX('-', product_id, 6) - 1)
                 ELSE product_id END AS product_id,
            CAST(quantity_ordered AS INT) AS quantity_ordered,
            CAST(ABS(TRY_CAST(unit_price AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS unit_price_kes,
            CAST(ABS(TRY_CAST(line_total AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS line_total_kes,
            CAST(ABS(TRY_CAST(quantity_ordered AS DECIMAL(18,2)) * TRY_CAST(unit_price AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS calculated_line_total
        FROM {{ source('bronze', 'purchase_order_lines_raw') }}
        WHERE po_number IS NOT NULL AND product_id IS NOT NULL
    ),
    validated AS (
        SELECT
            *,
            CASE
                WHEN quantity_ordered <= 0 THEN 'Invalid quantity'
                WHEN unit_price_kes <= 0 THEN 'Invalid unit price'
                WHEN line_total_kes <= 0 THEN 'Invalid line total'
                WHEN calculated_line_total != line_total_kes THEN 'Line total mismatch'
                ELSE 'Valid' END AS quality_flag,
            LEFT(po_number, 2) AS po_prefix,
            TRY_CAST(RIGHT(po_number, 8) AS INT) AS po_sequence_number,
            CONCAT(po_number, '_', line_number) AS po_line_key,
            CAST(line_total_kes / NULLIF(quantity_ordered, 0) AS DECIMAL(18,2)) AS calculated_unit_price,
            -- Landed cost = line total * 1.10
            CAST(line_total_kes * 1.10 AS DECIMAL(18,2)) AS landed_cost_kes,
            -- Estimated VAT = line total * 16% (Kenya standard rate)
            CAST(line_total_kes * 0.16 AS DECIMAL(18,2)) AS estimated_vat_kes
        FROM base
    ),
    dedup AS (
        SELECT
            po_line_key, po_number, line_number, product_id,
            quantity_ordered, unit_price_kes, line_total_kes,
            calculated_unit_price, landed_cost_kes, estimated_vat_kes,
            po_prefix, po_sequence_number, quality_flag,
            GETDATE() AS etl_load_date,
            CAST('bronze.purchase_order_lines_raw' AS NVARCHAR(100)) AS etl_source
        FROM validated
        WHERE po_number NOT LIKE '%DUP'
    ),
    aggregated AS (
        SELECT
            po_number, product_id,
            SUM(quantity_ordered)  AS quantity_ordered,
            SUM(line_total_kes)    AS line_total_kes,
            SUM(landed_cost_kes)   AS landed_cost_kes,
            SUM(estimated_vat_kes) AS estimated_vat_kes,
            MAX(unit_price_kes)    AS unit_price_kes,
            MAX(calculated_unit_price) AS calculated_unit_price,
            MAX(po_prefix) AS po_prefix,
            MAX(po_sequence_number) AS po_sequence_number,
            CASE WHEN COUNT(CASE WHEN quality_flag != 'Valid' THEN 1 END) > 0
                 THEN 'Contains Invalid Lines' ELSE 'Valid' END AS quality_flag,
            MAX(etl_load_date) AS etl_load_date,
            MAX(etl_source)    AS etl_source
        FROM dedup
        GROUP BY po_number, product_id
    )
    SELECT
        CAST(CONCAT(po_number, '_', ROW_NUMBER() OVER (PARTITION BY po_number ORDER BY product_id)) AS NVARCHAR(100)) AS po_line_key,
        CAST(po_number AS NVARCHAR(50)) AS po_number,
        ROW_NUMBER() OVER (PARTITION BY po_number ORDER BY product_id) AS line_number,
        CAST(product_id AS NVARCHAR(50)) AS product_id,
        quantity_ordered, unit_price_kes, line_total_kes,
        calculated_unit_price, landed_cost_kes, estimated_vat_kes,
        CAST(po_prefix AS VARCHAR(10)) AS po_prefix,
        po_sequence_number,
        CAST(quality_flag AS VARCHAR(30)) AS quality_flag,
        etl_load_date, etl_source

    FROM aggregated;
