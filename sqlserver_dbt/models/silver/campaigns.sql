WITH main AS (
        SELECT
            campaign_id,
            campaign_name,
            campaign_type,
            -- Default channel to 'Digital' if raw value is NULL
            CASE WHEN channel IS NULL THEN 'Digital' ELSE channel END AS channel,
            CAST(start_date AS DATE) AS start_date,
            CAST(end_date   AS DATE) AS end_date,
            CAST(budget_kes       AS DECIMAL(18,2)) AS budget_kes,
            CAST(actual_spend_kes AS DECIMAL(18,2)) AS actual_spend_kes,
            CAST(discount_rate    AS DECIMAL(9,4))  AS discount_rate
        FROM {{ source('bronze', 'campaigns_raw') }}
        -- Drop duplicate rows flagged with a '-DUP' suffix
        WHERE campaign_id NOT LIKE '%DUP'
    )
    SELECT
        CAST(campaign_id    AS NVARCHAR(50))  AS campaign_id,
        CAST(campaign_name  AS NVARCHAR(200)) AS campaign_name,
        CAST(campaign_type  AS NVARCHAR(50))  AS campaign_type,
        CAST(channel        AS NVARCHAR(50))  AS channel,
        start_date,
        end_date,
        -- Days between start and end
        DATEDIFF(DAY, start_date, end_date) AS campaign_duration_days,
        budget_kes,
        actual_spend_kes,
        -- Positive = under budget, negative = over budget
        budget_kes - actual_spend_kes AS variance,
        discount_rate

    FROM main;
