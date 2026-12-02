WITH cleaned AS (
        SELECT
            -- Handle date sentinel
            CAST(CASE
                WHEN snapshot_date = '2023-13-45' THEN '2023-12-25'
                ELSE snapshot_date
            END AS DATE) AS snapshot_date_clean,

            -- Strip '-DUP' suffix from store_id
            CAST(CASE
                WHEN store_id LIKE '%-DUP%'
                    THEN LEFT(store_id, CHARINDEX('-DUP', store_id) - 1)
                ELSE store_id
            END AS NVARCHAR(50)) AS store_id_clean,

            -- Strip '-DUP' suffix from product_id (exact removal, not position-based)
            CAST(CASE
                WHEN product_id LIKE '%-DUP'
                    THEN REPLACE(product_id, '-DUP', '')
                ELSE product_id
            END AS NVARCHAR(50)) AS product_id_clean,

            CAST(on_hand_quantity AS INT) AS on_hand_quantity,
            CAST(reorder_point    AS DECIMAL(18,2)) AS reorder_point,
            CAST(safety_stock     AS INT) AS safety_stock

        FROM {{ source('bronze', 'inventory_snapshots_raw') }}
        -- Only filter rows where the date itself carries the -DUP suffix
        WHERE snapshot_date NOT LIKE '%-DUP'
    ),

    -- Deduplicate on the natural key: keep the row with the highest on_hand_quantity.
    -- (If two rows exist for the same store-product-date, prefer the populated one.)
    deduplicated AS (
        SELECT
            *,
            ROW_NUMBER() OVER (
                PARTITION BY snapshot_date_clean, store_id_clean, product_id_clean
                ORDER BY on_hand_quantity DESC
            ) AS rn
        FROM cleaned
        WHERE store_id_clean   IS NOT NULL
          AND product_id_clean IS NOT NULL
          AND snapshot_date_clean IS NOT NULL
    )

    SELECT
        ROW_NUMBER() OVER (
            ORDER BY snapshot_date_clean, store_id_clean, product_id_clean
        ) AS inventory_key,

        snapshot_date_clean AS snapshot_date,
        store_id_clean      AS store_id,
        product_id_clean    AS product_id,

        on_hand_quantity,
        reorder_point,
        safety_stock,

        -- Quality flags — useful downstream in Gold
        CAST(CASE
            WHEN on_hand_quantity < 0                              THEN 'Negative on-hand'
            WHEN reorder_point IS NULL OR reorder_point < 0         THEN 'Invalid reorder point'
            WHEN safety_stock IS NULL OR safety_stock < 0           THEN 'Invalid safety stock'
            WHEN on_hand_quantity < safety_stock                    THEN 'Below safety stock'
            WHEN on_hand_quantity < reorder_point                   THEN 'Below reorder point'
            ELSE 'Valid'
        END AS VARCHAR(50)) AS quality_flag,

        -- Stock status — business-friendly classification
        CAST(CASE
            WHEN on_hand_quantity < 0                     THEN 'Negative Stock'
            WHEN on_hand_quantity = 0                     THEN 'Out of Stock'
            WHEN on_hand_quantity < safety_stock          THEN 'Below Safety Stock'
            WHEN on_hand_quantity < reorder_point         THEN 'Below Reorder Point'
            ELSE 'Healthy'
        END AS VARCHAR(30)) AS stock_status,

        -- Useful derived measures
        on_hand_quantity - reorder_point AS units_above_reorder,
        on_hand_quantity - safety_stock  AS units_above_safety,

        GETDATE() AS etl_load_date,
        CAST('bronze.inventory_snapshots_raw' AS NVARCHAR(100)) AS etl_source


    FROM deduplicated
    WHERE rn = 1;
