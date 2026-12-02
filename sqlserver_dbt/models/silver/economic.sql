WITH base AS (
        SELECT
            county,
            DATEFROMPARTS(CAST(LEFT(year_month, 4) AS INT), CAST(RIGHT(year_month, 2) AS INT), 1) AS month_start_date,
            EOMONTH(DATEFROMPARTS(CAST(LEFT(year_month, 4) AS INT), CAST(RIGHT(year_month, 2) AS INT), 1)) AS [date],
            CAST(gdp_growth_pct      AS DECIMAL(9,4))  AS gdp_growth_pct,
            CAST(inflation_pct       AS DECIMAL(9,4))  AS inflation_pct,
            CAST(unemployment_pct    AS DECIMAL(9,4))  AS unemployment_pct,
            CAST(consumer_confidence AS DECIMAL(9,4))  AS consumer_confidence,
            CAST(retail_sales_index  AS DECIMAL(18,2)) AS retail_sales_index,
            CAST(fuel_price_kes      AS DECIMAL(18,2)) AS fuel_price_kes,
            CAST(usd_kes_rate        AS DECIMAL(18,4)) AS usd_kes_rate
        FROM {{ source('bronze', 'economic_raw') }}
    )
    SELECT
        CAST(CONCAT(county, '_', FORMAT([date], 'yyyyMM')) AS NVARCHAR(100)) AS economic_id,
        CAST(county AS NVARCHAR(100)) AS county,
        [date], month_start_date,
        YEAR([date])  AS calendar_year,
        MONTH([date]) AS calendar_month,
        DATEPART(QUARTER, [date]) AS calendar_quarter,
        CAST(CONCAT('Q', DATEPART(QUARTER, [date]), ' ', YEAR([date])) AS VARCHAR(10)) AS quarter_label,
        CAST(FORMAT([date], 'MMMM') AS VARCHAR(20)) AS month_name,
        gdp_growth_pct, inflation_pct, unemployment_pct, consumer_confidence,
        retail_sales_index, fuel_price_kes, usd_kes_rate,
        -- Inflation-adjusted retail sales index
        CAST(retail_sales_index * (100.0 / (100.0 + inflation_pct)) AS DECIMAL(18,2)) AS real_retail_sales_index,
        -- Weighted composite score (unemployment 40%, confidence 30%, GDP 30%)
        CAST((100 - unemployment_pct) * 0.4 + consumer_confidence * 0.3 + (50 + gdp_growth_pct * 5) * 0.3 AS DECIMAL(9,2)) AS economic_health_score,
        CAST(CASE
            WHEN gdp_growth_pct IS NULL THEN 'Missing GDP'
            WHEN inflation_pct < 0 OR inflation_pct > 50 THEN 'Invalid inflation'
            WHEN unemployment_pct < 0 OR unemployment_pct > 100 THEN 'Invalid unemployment'
            WHEN consumer_confidence < 0 OR consumer_confidence > 100 THEN 'Invalid confidence'
            WHEN retail_sales_index < 0 THEN 'Invalid retail index'
            WHEN fuel_price_kes <= 0 THEN 'Invalid fuel price'
            WHEN usd_kes_rate <= 0 THEN 'Invalid exchange rate'
            ELSE 'Valid' END AS VARCHAR(50)) AS quality_flag,
        CAST(CASE
            WHEN gdp_growth_pct > 10 THEN 'High Growth Alert'
            WHEN gdp_growth_pct < -5 THEN 'Recession Alert'
            WHEN inflation_pct > 20  THEN 'Hyperinflation Alert'
            WHEN usd_kes_rate > 200  THEN 'Currency Crisis Alert'
            ELSE 'Normal Range' END AS VARCHAR(50)) AS outlier_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.economic_raw' AS NVARCHAR(100)) AS etl_source

    FROM base
    WHERE [date] IS NOT NULL;
