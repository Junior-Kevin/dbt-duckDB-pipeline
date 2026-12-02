SELECT
        ROW_NUMBER() OVER (ORDER BY [quarter], competitor_id, competitor_store_id) AS comp_qtr_key,
        CAST(competitor_id       AS NVARCHAR(50)) AS competitor_id,
        CAST(competitor_store_id AS NVARCHAR(50)) AS competitor_store_id,
        CAST(CONCAT(RIGHT(quarter,2),' ',LEFT(quarter,4)) AS NVARCHAR(20)) AS [quarter],
        TRY_CONVERT(BIGINT, revenue_kes)            AS revenue_kes,
        TRY_CONVERT(DECIMAL(9,4), market_share_pct) AS market_share_pct

    FROM {{ source('bronze', 'competitor_quarterly_raw') }};
