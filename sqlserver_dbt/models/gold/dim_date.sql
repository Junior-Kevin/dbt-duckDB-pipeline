{{ config(
    post_hook=[
        "CREATE UNIQUE CLUSTERED INDEX [CX_dim_date_date_id] ON {{ this }} ([date_id])"
    ]
) }}

WITH source_dates AS (
            SELECT start_date AS [date] FROM {{ ref('campaigns') }}
            UNION ALL SELECT registration_date FROM {{ ref('crm') }}
            UNION ALL SELECT order_date FROM {{ ref('ecommerce_orders') }}
            UNION ALL SELECT [date] FROM {{ ref('economic') }}
            UNION ALL SELECT feedback_date FROM {{ ref('feedback') }}
            UNION ALL SELECT transaction_date FROM {{ ref('gl_transactions') }}
            UNION ALL SELECT receipt_date FROM {{ ref('goods_receipts') }}
            UNION ALL SELECT movement_date FROM {{ ref('inventory_movements') }}
            UNION ALL SELECT snapshot_date FROM {{ ref('inventory_snapshots') }}
            UNION ALL SELECT transaction_date FROM {{ ref('loyalty_transactions') }}
            UNION ALL SELECT transaction_date FROM {{ ref('pos_transactions') }}
            UNION ALL SELECT return_date FROM {{ ref('sales_returns') }}
            UNION ALL SELECT interaction_date FROM {{ ref('service_interactions') }}
            UNION ALL SELECT [date] FROM {{ ref('store_daily_financials') }}
        ),
        bounds AS (
            SELECT MIN([date]) AS min_date, MAX([date]) AS max_date
            FROM source_dates
            WHERE [date] IS NOT NULL
        ),
        date_spine AS (
            SELECT DATEADD(DAY, generated_dates.value, bounds.min_date) AS [date]
            FROM bounds
            CROSS APPLY GENERATE_SERIES(
                0,
                DATEDIFF(DAY, bounds.min_date, bounds.max_date),
                1
            ) AS generated_dates
            WHERE bounds.min_date IS NOT NULL
        )
        SELECT
            CONVERT(INT, CONVERT(CHAR(8), [date], 112)) AS date_id,
            [date],
            DATEPART(WEEKDAY, [date]) AS day_of_week,
            DATENAME(WEEKDAY, [date]) AS day_name,
            LEFT(DATENAME(WEEKDAY, [date]), 3) AS day_name_short,
            DAY([date]) AS day_of_month,
            DATEPART(DAYOFYEAR, [date]) AS day_of_the_year,
            DATEPART(WEEK, [date]) AS week_of_year,
            MONTH([date]) AS [month],
            DATENAME(MONTH, [date]) AS month_name,
            LEFT(DATENAME(MONTH, [date]), 3) AS month_name_short,
            DATEFROMPARTS(YEAR([date]), MONTH([date]), 1) AS year_month,
            DATEPART(QUARTER, [date]) AS [quarter],
            CONCAT(N'Q', DATEPART(QUARTER, [date]), N' ', YEAR([date])) AS quarter_name,
            YEAR([date]) AS [year],
            CONCAT(YEAR(DATEADD(MONTH, -6, [date])), N'/', YEAR(DATEADD(MONTH, 6, [date]))) AS fiscal_year,
            DATEPART(QUARTER, DATEADD(MONTH, -6, [date])) AS fiscal_quarter,
            CONVERT(VARCHAR(3), CASE WHEN DATEDIFF(DAY, CONVERT(DATE, '19000101'), [date]) % 7 IN (5, 6) THEN 'yes' ELSE 'no' END) AS is_weekend

        FROM date_spine
