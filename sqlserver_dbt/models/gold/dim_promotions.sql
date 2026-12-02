SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY promotion_id)) AS promotion_key,
            promotion_id, promotion_name, promotion_status,
            campaign_length_tier AS promotion_length_tier, discount_type,
            discount_amount_or_percent, discount_description, is_active

        FROM {{ ref('promotions') }};
