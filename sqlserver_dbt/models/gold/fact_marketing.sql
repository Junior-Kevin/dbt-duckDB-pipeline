SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY p.promotion_id)) AS marketing_key,
            dp.promotion_key,
            p.start_date AS promotion_start_date,
            p.end_date AS promotion_end_date,
            p.campaign_duration_days AS promotion_duration_days,
            dc.campaign_key,
            c.start_date AS campaign_start_date,
            c.end_date AS campaign_end_date,
            c.campaign_duration_days,
            p.discount_type,
            p.discount_value,
            p.is_active,
            p.days_until_start,
            p.days_since_ended,
            c.budget_kes AS campaign_budget,
            c.actual_spend_kes AS campaign_budget_actual_spend,
            c.variance AS campaign_budget_variance

        FROM {{ ref('promotions') }} p
        LEFT JOIN {{ ref('campaigns') }} c ON p.campaign_id = c.campaign_id
        LEFT JOIN {{ ref('dim_promotions') }} dp ON p.promotion_id = dp.promotion_id
        LEFT JOIN {{ ref('dim_campaigns') }} dc ON p.campaign_id = dc.campaign_id;
