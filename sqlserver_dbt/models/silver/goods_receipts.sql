WITH base AS (
        SELECT
            receipt_id, po_number,
            CAST(CASE WHEN receipt_date = '2023-13-45' THEN '2023-12-25' ELSE receipt_date END AS DATE) AS receipt_date,
            product_id,
            CAST(quantity_received AS INT) AS quantity_received,
            receiving_notes
        FROM {{ source('bronze', 'goods_receipts_raw') }}
        WHERE receipt_id IS NOT NULL AND po_number IS NOT NULL
    ),
    cleaned AS (
        SELECT
            receipt_id, product_id,
            UPPER(TRIM(po_number)) AS po_number_clean,
            receipt_date,
            YEAR(receipt_date)  AS receipt_year,
            MONTH(receipt_date) AS receipt_month,
            DATEPART(QUARTER, receipt_date) AS receipt_quarter,
            FORMAT(receipt_date, 'yyyy-MM') AS receipt_year_month,
            quantity_received,
            -- Replace literal 'NULL' string with an actual description
            COALESCE(CASE WHEN receiving_notes = 'NULL' THEN NULL ELSE receiving_notes END,
                     'No issues recorded') AS receiving_notes_clean,
            CASE
                WHEN receiving_notes LIKE '%Damaged%' THEN 'Damaged Goods'
                WHEN receiving_notes LIKE '%Wrong%'   THEN 'Wrong Items'
                WHEN receiving_notes LIKE '%OK%'      THEN 'Good Condition'
                WHEN receiving_notes IS NULL OR receiving_notes = 'NULL' THEN 'No Issues Recorded'
                ELSE 'Other Issue' END AS receipt_quality_category,
            CASE WHEN receiving_notes IN ('Damaged in transit', 'Wrong items', 'Shortage') THEN 1 ELSE 0 END AS has_quality_issue,
            CASE
                WHEN quantity_received <= 0 THEN 'Invalid quantity'
                WHEN receipt_date > GETDATE() THEN 'Future receipt date'
                WHEN receipt_date < '2015-01-01' THEN 'Suspicious old date'
                WHEN product_id IS NULL THEN 'Missing product'
                ELSE 'Valid' END AS quality_flag
        FROM base
    )
    SELECT
        CAST(receipt_id AS NVARCHAR(50)) AS receipt_key,
        CAST(receipt_id AS NVARCHAR(50)) AS receipt_id,
        CAST(po_number_clean AS NVARCHAR(50)) AS po_number,
        CAST(product_id AS NVARCHAR(50)) AS product_id,
        receipt_date, quantity_received,
        CAST(receiving_notes_clean AS NVARCHAR(500)) AS receiving_notes,
        CAST(receipt_quality_category AS VARCHAR(50)) AS receipt_quality_category,
        CAST(has_quality_issue AS BIT) AS has_quality_issue,
        receipt_year, receipt_month, receipt_quarter,
        CAST(receipt_year_month AS VARCHAR(7)) AS receipt_year_month,
        CAST(quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.goods_receipts_raw' AS NVARCHAR(100)) AS etl_source

    FROM cleaned
    WHERE quantity_received > 0;
