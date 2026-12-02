WITH base AS (
        SELECT
            movement_id,
            CAST(CASE WHEN movement_date = '2023-13-45' THEN '2022-10-15' ELSE movement_date END AS DATE) AS movement_date,
            store_id, product_id, movement_type,
            CAST(quantity      AS DECIMAL(18,4)) AS quantity,
            CAST(unit_cost_kes AS DECIMAL(18,2)) AS unit_cost_kes
        FROM {{ source('bronze', 'inventory_movements_raw') }}
        WHERE movement_date IS NOT NULL
          AND movement_id NOT LIKE '%DUP'
    ),
    cleaned AS (
        SELECT
            movement_id,
            movement_date,
            -- Strip '-DUP' suffix from store_id
            CASE WHEN store_id LIKE '%-DUP%'
                 THEN LEFT(store_id, CHARINDEX('-DUP', store_id) - 1)
                 ELSE store_id END AS store_id_clean,
            -- Strip '-DUP' suffix from product_id
            CASE WHEN product_id LIKE '%-DUP'
                 THEN REPLACE(product_id, '-DUP', '')
                 ELSE product_id END AS product_id_clean,
            movement_type,
            ABS(quantity) AS quantity_absolute,
            quantity AS quantity_raw,
            -- Signed quantity: outbound movements are negative, inbound positive.
            -- ADJUSTMENT preserves the source sign (can be either direction).
            CASE
                WHEN movement_type IN ('SALE','TRANSFER_OUT','ADJUSTMENT_OUT','DAMAGE','LOSS')
                    THEN -ABS(quantity)
                WHEN movement_type = 'ADJUSTMENT'
                    THEN quantity
                ELSE ABS(quantity)
            END AS quantity_signed,
            unit_cost_kes,
            CAST(ABS(quantity) * unit_cost_kes AS DECIMAL(18,2)) AS movement_value_kes,
            YEAR(movement_date)              AS movement_year,
            MONTH(movement_date)             AS movement_month,
            DATEPART(QUARTER, movement_date) AS movement_quarter,
            FORMAT(movement_date, 'yyyy-MM') AS movement_year_month,
            FORMAT(movement_date, 'MMMM')    AS movement_month_name,
            CASE
                WHEN movement_type IN ('SALE','TRANSFER_OUT','ADJUSTMENT_OUT','DAMAGE','LOSS')
                     AND quantity > 0
                    THEN 'Positive quantity for outbound'
                WHEN movement_type IN ('RECEIPT','TRANSFER_IN','ADJUSTMENT_IN','RETURN')
                     AND quantity < 0
                    THEN 'Negative quantity for inbound'
                ELSE 'Valid sign'
            END AS sign_validation_flag
        FROM base
    ),
    with_running AS (
        SELECT
            *,
            -- Stock level per product-store at each movement.
            -- Partitioned by cleaned product_id so '-DUP' variants share a ledger.
            SUM(quantity_signed) OVER (
                PARTITION BY product_id_clean, store_id_clean
                ORDER BY movement_date, movement_id
                ROWS UNBOUNDED PRECEDING
            ) AS running_quantity,

            -- Cumulative flow per product across all stores
            SUM(quantity_signed) OVER (
                PARTITION BY product_id_clean
                ORDER BY movement_date, movement_id
                ROWS UNBOUNDED PRECEDING
            ) AS cumulative_sum_by_product,

            -- Rolling 3-movement demand velocity, per store.
            -- Sums signed quantities over the current and previous 2 movements.
            SUM(quantity_signed) OVER (
                PARTITION BY product_id_clean, store_id_clean
                ORDER BY movement_date, movement_id
                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
            ) AS moving_sum_3_transactions
        FROM cleaned
    )
    SELECT
        CAST(CONCAT(movement_id, '_', FORMAT(movement_date, 'yyyyMMdd')) AS NVARCHAR(100)) AS inventory_movement_key,
        CAST(movement_id AS NVARCHAR(50)) AS movement_id,
        movement_date,
        CAST(store_id_clean   AS NVARCHAR(50)) AS store_id,
        CAST(product_id_clean AS NVARCHAR(50)) AS product_id,
        CAST(movement_type    AS NVARCHAR(50)) AS movement_type,
        CAST(quantity_signed   AS DECIMAL(18,2)) AS quantity,
        CAST(quantity_absolute AS DECIMAL(18,2)) AS quantity_absolute,
        unit_cost_kes,
        movement_value_kes,
        CAST(running_quantity            AS DECIMAL(18,2)) AS running_quantity,
        CAST(cumulative_sum_by_product   AS DECIMAL(18,2)) AS cumulative_sum_by_product,
        CAST(moving_sum_3_transactions   AS DECIMAL(18,2)) AS moving_sum_3_transactions,
        CAST(CASE
            WHEN running_quantity < 0                    THEN 'Negative stock alert'
            WHEN running_quantity = 0                    THEN 'Zero stock'
            WHEN running_quantity BETWEEN 1 AND 50       THEN 'Low stock'
            WHEN running_quantity BETWEEN 51 AND 200     THEN 'Adequate stock'
            WHEN running_quantity > 200                  THEN 'Excess stock'
            ELSE 'Unknown'
        END AS VARCHAR(30)) AS inventory_status,
        CAST(CASE
            WHEN moving_sum_3_transactions > 100         THEN 'High demand - Reorder now'
            WHEN moving_sum_3_transactions BETWEEN 30 AND 100 THEN 'Normal demand'
            WHEN moving_sum_3_transactions BETWEEN 1 AND 29   THEN 'Low demand - Reduce stock'
            WHEN moving_sum_3_transactions = 0           THEN 'No recent activity'
            ELSE 'Insufficient data'
        END AS VARCHAR(30)) AS demand_velocity,
        movement_year, movement_month, movement_quarter,
        CAST(movement_year_month AS VARCHAR(7))  AS movement_year_month,
        CAST(movement_month_name AS VARCHAR(20)) AS movement_month_name,
        CAST(sign_validation_flag AS VARCHAR(50)) AS sign_validation_flag,
        CAST(CASE
            WHEN movement_id IS NULL THEN 'Missing movement ID'
            WHEN store_id_clean IS NULL OR store_id_clean = '' THEN 'Missing store'
            WHEN product_id_clean IS NULL OR product_id_clean = '' THEN 'Missing product'
            WHEN movement_type NOT IN ('SALE','RECEIPT','TRANSFER_IN','TRANSFER_OUT',
                                       'ADJUSTMENT','ADJUSTMENT_IN','ADJUSTMENT_OUT',
                                       'DAMAGE','LOSS','RETURN')
                THEN 'Invalid movement type'
            WHEN quantity_absolute IS NULL OR quantity_absolute = 0 THEN 'Zero/null quantity'
            WHEN unit_cost_kes IS NULL OR unit_cost_kes <= 0 THEN 'Invalid unit cost'
            WHEN running_quantity < 0 THEN 'Negative inventory'
            ELSE 'Valid'
        END AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.inventory_movements_raw' AS NVARCHAR(100)) AS etl_source

    FROM with_running;
