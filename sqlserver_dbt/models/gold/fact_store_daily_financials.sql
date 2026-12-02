{{ config(
    post_hook=[
        "CREATE NONCLUSTERED INDEX [IX_fact_financial_date_store] ON {{ this }} ([financial_date], [store_key])"
    ]
) }}

SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY f.[date], f.store_id
            )) AS store_daily_financial_sk,
            ISNULL(ds.store_key, -1) AS store_key,
            f.[date] AS financial_date,
            f.sales_kes,
            f.cost_of_goods_sold,
            f.gross_margin,
            f.operating_expenses,
            f.net_profit,
            CONVERT(DECIMAL(9,2), CASE WHEN f.sales_kes = 0 THEN 0
                ELSE f.gross_margin * 100.0 / f.sales_kes END) AS gross_margin_pct,
            CONVERT(DECIMAL(9,2), CASE WHEN f.sales_kes = 0 THEN 0
                ELSE f.net_profit * 100.0 / f.sales_kes END) AS net_profit_pct,
            GETDATE() AS etl_load_date,
            CONVERT(NVARCHAR(100), N'gold.fact_store_daily_financials') AS etl_source

        FROM {{ ref('store_daily_financials') }} f
        LEFT JOIN {{ ref('dim_store_bridge') }} ds ON f.store_id = ds.store_id;
