WITH experience AS (
    SELECT
                si.interaction_id,
                dc.customer_key,
                ce.cst_exp_junk_key,
                si.interaction_date,
                si.satisfaction_score AS rating
            FROM {{ ref('service_interactions') }} si
            LEFT JOIN {{ ref('dim_customers') }} dc ON si.customer_id = dc.customer_id
            LEFT JOIN {{ ref('dim_customer_exp_junk') }} ce
                ON si.channel = ce.channel
               AND si.rating_label = ce.rating_label
               AND si.issue_type = ce.issue_type
            UNION ALL
            SELECT
                f.feedback_id,
                dc.customer_key,
                ce.cst_exp_junk_key,
                f.feedback_date,
                f.rating
            FROM {{ ref('feedback') }} f
            LEFT JOIN {{ ref('dim_customers') }} dc ON f.customer_id = dc.customer_id
            LEFT JOIN {{ ref('dim_customer_exp_junk') }} ce
                ON ce.channel = N'phone'
               AND f.rating_label = ce.rating_label
               AND f.category = ce.issue_type
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY interaction_date, interaction_id)) AS customer_experience_key,
            interaction_id, customer_key, cst_exp_junk_key, interaction_date, rating

        FROM experience;
