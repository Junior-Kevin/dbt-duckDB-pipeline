WITH base AS (
        SELECT
            promotion_id, campaign_id ,promotion_name,
            CAST(start_date AS DATE) AS start_date,
            CAST(end_date   AS DATE) AS end_date,
            LOWER(TRIM(discount_type)) AS discount_type,
            CAST(discount_value AS DECIMAL(18,2)) AS discount_value
        FROM {{ source('bronze', 'promotions_raw') }}
        WHERE promotion_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            promotion_id, campaign_id , promotion_name,
            -- Extract short name from "Promotion_XXXX_NNN" pattern
            CAST(CASE WHEN promotion_name LIKE 'Promotion_%'
                      THEN SUBSTRING(promotion_name, 11, LEN(promotion_name) - 10)
                      ELSE promotion_name END AS NVARCHAR(200)) AS promotion_short_name,
            start_date, end_date,
            DATEDIFF(DAY, start_date, end_date) AS campaign_duration_days,
            CASE
                WHEN start_date > GETDATE() THEN 'Scheduled (Future)'
                WHEN end_date < GETDATE() THEN 'Completed (Past)'
                WHEN start_date <= GETDATE() AND end_date >= GETDATE() THEN 'Active (Ongoing)'
                ELSE 'Unknown' END AS promotion_status,
            CASE
                WHEN discount_type IN ('fixed','amount') THEN 'Fixed Amount (KES)'
                WHEN discount_type IN ('percentage','percent','%') THEN 'Percentage (%)'
                ELSE 'Unknown Type' END AS discount_type_clean,
            discount_value,
            CASE
                WHEN discount_type IN ('fixed','amount') THEN CONCAT('KES ', FORMAT(discount_value, 'N0'), ' off')
                WHEN discount_type IN ('percentage','percent','%') THEN CONCAT(CAST(discount_value AS INT), '% off')
                ELSE 'Unknown discount' END AS discount_description,
            CASE
                WHEN DATEDIFF(DAY, start_date, end_date) <= 7  THEN 'Flash Sale (≤7 days)'
                WHEN DATEDIFF(DAY, start_date, end_date) <= 30 THEN 'Short Campaign (8-30 days)'
                WHEN DATEDIFF(DAY, start_date, end_date) <= 90 THEN 'Standard Campaign (31-90 days)'
                ELSE 'Long Campaign (>90 days)' END AS campaign_length_tier,
            CASE
                WHEN start_date > end_date THEN 'Invalid - Start after end'
                WHEN discount_value <= 0 THEN 'Invalid discount value'
                WHEN discount_type NOT IN ('fixed','percentage','amount','percent','%') THEN 'Invalid discount type'
                WHEN start_date IS NULL OR end_date IS NULL THEN 'Missing dates'
                ELSE 'Valid' END AS quality_flag
        FROM base
    )
    SELECT
        CAST(promotion_id AS NVARCHAR(50)) AS promotion_key,
        CAST(promotion_id AS NVARCHAR(50)) AS promotion_id,
		CAST(campaign_id AS NVARCHAR(50)) AS campaign_id,
        CAST(promotion_name AS NVARCHAR(200)) AS promotion_name,
        promotion_short_name,
        start_date, end_date, campaign_duration_days,
        CAST(promotion_status AS VARCHAR(30)) AS promotion_status,
        CAST(campaign_length_tier AS VARCHAR(50)) AS campaign_length_tier,
        CAST(discount_type_clean AS VARCHAR(30)) AS discount_type,
        discount_value,
        discount_value AS discount_amount_or_percent,
        CAST(discount_description AS NVARCHAR(200)) AS discount_description,
        CAST(CASE WHEN start_date <= GETDATE() AND end_date >= GETDATE() THEN 1 ELSE 0 END AS BIT) AS is_active,
        CASE WHEN start_date > GETDATE() THEN DATEDIFF(DAY, GETDATE(), start_date) ELSE 0 END AS days_until_start,
        CASE WHEN end_date   < GETDATE() THEN DATEDIFF(DAY, end_date, GETDATE())   ELSE 0 END AS days_since_ended,
        CAST(quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.promotions_raw' AS NVARCHAR(100)) AS etl_source

    FROM cleaned
    WHERE quality_flag = 'Valid' AND promotion_id NOT LIKE '%DUP';
