SELECT
        CAST(store_id AS NVARCHAR(50)) AS store_id,
        CAST([date] AS DATE) AS [date],
        CAST(sales_kes          AS DECIMAL(18,2)) AS sales_kes,
        CAST(cost_of_goods_sold AS DECIMAL(18,2)) AS cost_of_goods_sold,
        CAST(gross_margin       AS DECIMAL(18,2)) AS gross_margin,
        CAST(operating_expenses AS DECIMAL(18,2)) AS operating_expenses,
        CAST(net_profit         AS DECIMAL(18,2)) AS net_profit

    FROM {{ source('bronze', 'store_daily_financials_raw') }};
