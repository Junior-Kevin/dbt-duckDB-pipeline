WITH payment_methods AS (
    SELECT DISTINCT payment_method FROM {{ ref('pos_transactions') }} WHERE payment_method IS NOT NULL
            UNION
            SELECT DISTINCT payment_method FROM {{ ref('ecommerce_orders') }} WHERE payment_method IS NOT NULL
        ),
        order_statuses AS (
            SELECT DISTINCT order_status FROM {{ ref('ecommerce_orders') }} WHERE order_status IS NOT NULL
            UNION SELECT CONVERT(VARCHAR(30), 'delivered')
        ),
        return_reasons AS (
            SELECT DISTINCT return_reason FROM {{ ref('sales_returns') }} WHERE return_reason IS NOT NULL
            UNION SELECT CAST(NULL AS NVARCHAR(200))
        ),
        combinations AS (
            SELECT payment_method, order_status, return_reason
            FROM payment_methods CROSS JOIN order_statuses CROSS JOIN return_reasons
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY payment_method, order_status, return_reason)) AS sales_junk_key,
            payment_method, order_status, return_reason

        FROM combinations;
