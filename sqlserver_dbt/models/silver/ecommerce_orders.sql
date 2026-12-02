WITH pattern_analysis AS (
        SELECT
            order_id, order_date, customer_id, delivery_address,
            payment_method, status, total_amount,
            -- Count commas: tells us which pattern we're looking at
            LEN(total_amount) - LEN(REPLACE(total_amount, ',', '')) AS comma_count,
            TRY_CAST(payment_method AS INT) AS payment_method_numeric,
            TRY_CAST(status         AS INT) AS status_numeric
        FROM {{ source('bronze', 'ecommerce_orders_raw') }}
    ),
    split_data AS (
        SELECT p.*, value, ordinal AS position
        FROM pattern_analysis p
        CROSS APPLY STRING_SPLIT(
            CASE WHEN p.total_amount IS NULL OR p.total_amount = ''
                 THEN 'NULL,NULL,NULL'
                 ELSE p.total_amount END,
            ',',
            1
        )
    ),
    final_data AS (
        SELECT
            order_id, order_date, customer_id, delivery_address, comma_count,
            payment_method_numeric, status_numeric,
            ABS(CASE
                WHEN comma_count = 1 AND payment_method_numeric IS NOT NULL THEN payment_method_numeric
                WHEN comma_count = 2 AND status_numeric IS NOT NULL THEN status_numeric
                WHEN comma_count = 0 AND payment_method_numeric IS NOT NULL THEN payment_method_numeric
                ELSE 0 END) AS delivery_fee,
            CASE
                WHEN comma_count = 1 THEN ISNULL(TRIM(status), 'Unknown')
                WHEN comma_count = 2 THEN ISNULL(TRIM(MAX(CASE WHEN position = 1 THEN value END)), 'Unknown')
                WHEN comma_count = 0 THEN ISNULL(TRIM(payment_method), 'Unknown')
                ELSE 'Unknown' END AS payment_method,
            CASE
                WHEN comma_count = 1 THEN TRIM(MAX(CASE WHEN position = 1 THEN value END))
                WHEN comma_count = 2 THEN TRIM(MAX(CASE WHEN position = 2 THEN value END))
                WHEN comma_count = 0 THEN TRIM(status) END AS order_status,
            ABS(CASE
                WHEN comma_count = 1 THEN ISNULL(TRY_CAST(MAX(CASE WHEN position = 2 THEN value END) AS DECIMAL(18,2)), 0)
                WHEN comma_count = 2 THEN ISNULL(TRY_CAST(MAX(CASE WHEN position = 3 THEN value END) AS DECIMAL(18,2)), 0)
                WHEN comma_count = 0 THEN ISNULL(TRY_CAST(total_amount AS DECIMAL(18,2)), 0)
                ELSE 0 END) AS amount
        FROM split_data
        GROUP BY order_id, order_date, customer_id, delivery_address,
                 payment_method, status, total_amount, comma_count,
                 payment_method_numeric, status_numeric
    )
    SELECT
        CONVERT(INT, ROW_NUMBER() OVER (ORDER BY order_id)) AS ecommerce_key,
        CAST(ISNULL(order_id, 'Unknown') AS VARCHAR(50)) AS order_id,
        ISNULL(TRY_CAST(TRY_CAST(REPLACE(order_date, 'T', ' ') AS DATETIME) AS DATE), '1900-01-01') AS order_date,
        ISNULL(TRY_CAST(TRY_CAST(REPLACE(order_date, 'T', ' ') AS DATETIME) AS TIME(0)), '00:00:00') AS order_time,
        CASE WHEN customer_id IS NULL THEN 'Unknown'
             WHEN customer_id LIKE '%DUP' THEN SUBSTRING(customer_id, 1, CHARINDEX('D', customer_id) - 2)
             ELSE customer_id END AS customer_id,
        CAST(ISNULL(TRIM(REPLACE(delivery_address, '"', '')), 'Unknown') AS VARCHAR(500)) AS delivery_address,
        delivery_fee,
        CAST(payment_method AS VARCHAR(50)) AS payment_method,
        CAST(order_status AS VARCHAR(50)) AS order_status,
        amount,
        GETDATE() AS created_date,
        GETDATE() AS modified_date,
        CAST(GETDATE() AS DATE) AS data_load_date,
        'bronze.ecommerce_orders_raw' AS source_system,
        CONVERT(UNIQUEIDENTIFIER, '{{ invocation_id }}') AS etl_batch_id
    FROM final_data;
