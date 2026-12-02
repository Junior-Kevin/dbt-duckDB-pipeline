SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY customer_id)) AS customer_key,
            customer_id, full_name, gender, birth_date, generation, age, age_band,
            phone, home_county, primary_store_id, town, customer_segment,
            acquisition_channel, registration_date, churn_date, loyalty_tier,
            communication_preferences, feedback_score, is_churned,
            tenure_days, tenure_months, tenure_band

        FROM {{ ref('crm') }};
