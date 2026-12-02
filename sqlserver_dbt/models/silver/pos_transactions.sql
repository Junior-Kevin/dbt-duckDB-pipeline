WITH base AS (
        SELECT
            REPLACE(transaction_id, ' ', '') AS transaction_id,
            transaction_date, store_id, customer_id, cashier_id, payment_method,
            CAST(total_amount AS DECIMAL(18,2)) AS total_amount
        FROM {{ source('bronze', 'pos_transactions_raw') }}
        WHERE transaction_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            b.transaction_id,
            CAST(LEFT(b.transaction_date, 10) AS DATE) AS transaction_date,
            CAST(SUBSTRING(b.transaction_date, 12, 8) AS TIME) AS transaction_time,
            CASE WHEN b.store_id LIKE '%-DUP%' THEN LEFT(b.store_id, CHARINDEX('-DUP', b.store_id) - 1) ELSE b.store_id END AS store_id_clean,
            CASE WHEN b.customer_id IS NULL THEN 'WALK-IN-CUSTOMER'
                 WHEN b.customer_id LIKE '%-DUP%' THEN LEFT(b.customer_id, CHARINDEX('-DUP', b.customer_id) - 1)
                 ELSE b.customer_id END AS customer_id_clean,
            CASE WHEN b.cashier_id LIKE '%-DUP%' THEN LEFT(b.cashier_id, CHARINDEX('-DUP', b.cashier_id) - 1) ELSE b.cashier_id END AS cashier_id_clean,
            CASE WHEN b.payment_method = 'Mixed' THEN 'Mixed (Cash + Card)'
                 WHEN b.payment_method = 'Card' THEN 'Card'
                 WHEN b.payment_method = 'Cash' THEN 'Cash'
                 WHEN b.payment_method = 'Mobile Money' THEN 'Mobile Money'
                 WHEN b.payment_method = 'Cheque' THEN 'Cheque'
                 ELSE 'Other' END AS payment_method_clean,
            b.total_amount,
            YEAR(CAST(LEFT(b.transaction_date, 10) AS DATE))  AS transaction_year,
            MONTH(CAST(LEFT(b.transaction_date, 10) AS DATE)) AS transaction_month,
            DATEPART(QUARTER, CAST(LEFT(b.transaction_date, 10) AS DATE)) AS transaction_quarter,
            FORMAT(CAST(LEFT(b.transaction_date, 10) AS DATE), 'yyyy-MM') AS transaction_year_month,
            DATEPART(HOUR, CAST(SUBSTRING(b.transaction_date, 12, 8) AS TIME)) AS transaction_hour,
            DATEPART(WEEKDAY, CAST(LEFT(b.transaction_date, 10) AS DATE)) AS transaction_weekday_num,
            DATENAME(WEEKDAY, CAST(LEFT(b.transaction_date, 10) AS DATE)) AS transaction_weekday,
            CASE WHEN b.customer_id IS NULL THEN 'Walk-in (Unknown)'
                 WHEN b.customer_id LIKE '%-DUP%' THEN 'Registered (Needs merge)'
                 ELSE 'Registered Customer' END AS customer_type,
            CASE WHEN b.total_amount >= 1000000 THEN 'High Value (1M+ KES)'
                 WHEN b.total_amount >= 500000  THEN 'Medium-High (500K-1M KES)'
                 WHEN b.total_amount >= 100000  THEN 'Medium (100K-500K KES)'
                 WHEN b.total_amount >= 50000   THEN 'Low-Medium (50K-100K KES)'
                 ELSE 'Low Value (<50K KES)' END AS transaction_tier,
            CASE WHEN DATEPART(HOUR, CAST(SUBSTRING(b.transaction_date, 12, 8) AS TIME)) BETWEEN 6 AND 11  THEN 'Morning (6AM-11AM)'
                 WHEN DATEPART(HOUR, CAST(SUBSTRING(b.transaction_date, 12, 8) AS TIME)) BETWEEN 12 AND 16 THEN 'Afternoon (12PM-4PM)'
                 WHEN DATEPART(HOUR, CAST(SUBSTRING(b.transaction_date, 12, 8) AS TIME)) BETWEEN 17 AND 20 THEN 'Evening (5PM-8PM)'
                 ELSE 'Late Night (9PM-5AM)' END AS time_of_day,
            CASE WHEN CAST(LEFT(b.transaction_date, 10) AS DATE) > GETDATE() THEN 'Future date - Invalid'
                 WHEN CAST(LEFT(b.transaction_date, 10) AS DATE) < '2015-01-01' THEN 'Suspicious old date'
                 WHEN b.total_amount <= 0 THEN 'Invalid amount'
                 WHEN b.payment_method NOT IN ('Card','Cash','Mobile Money','Cheque','Mixed') THEN 'Invalid payment method'
                 ELSE 'Valid' END AS quality_flag
        FROM base b
    ),
    lines AS (
        -- Sum line totals from {{ ref('pos_line_items') }} so the header
        -- total matches the detail
        SELECT transaction_id, SUM(line_total) AS line_total
        FROM {{ ref('pos_line_items') }}
        GROUP BY transaction_id
    )
    SELECT
        ROW_NUMBER() OVER (ORDER BY c.transaction_id) AS pos_transaction_key,
        CAST(c.transaction_id AS NVARCHAR(50)) AS transaction_id,
        CAST(c.store_id_clean AS NVARCHAR(50)) AS store_id,
        CAST(c.customer_id_clean AS NVARCHAR(50)) AS customer_id,
        CAST(c.cashier_id_clean AS NVARCHAR(50)) AS cashier_id,
        c.transaction_date,
        c.transaction_time,
        CAST(l.line_total AS DECIMAL(18,2)) AS line_total,
        CAST(c.payment_method_clean AS VARCHAR(50)) AS payment_method,
        CAST(c.transaction_tier AS VARCHAR(50)) AS transaction_tier,
        CAST(c.customer_type AS VARCHAR(50)) AS customer_type,
        CAST(c.time_of_day AS VARCHAR(30)) AS time_of_day,
        c.transaction_year, c.transaction_month, c.transaction_quarter,
        CAST(c.transaction_year_month AS VARCHAR(7)) AS transaction_year_month,
        c.transaction_hour, c.transaction_weekday_num,
        CAST(c.transaction_weekday AS VARCHAR(20)) AS transaction_weekday,
        CAST(c.quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.pos_transactions_raw' AS NVARCHAR(100)) AS etl_source

    FROM cleaned c
    LEFT JOIN lines l ON c.transaction_id = l.transaction_id
    WHERE c.quality_flag != 'Future date - Invalid';
