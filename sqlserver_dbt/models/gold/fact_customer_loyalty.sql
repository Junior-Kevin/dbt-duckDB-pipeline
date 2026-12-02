SELECT
            lt.loyalty_transaction_key,
            lt.transaction_id,
            dc.customer_key,
            lt.order_id,
            clj.customer_loyalty_junk,
            lt.transaction_date,
            lt.points_earned,
            lt.points_redeemed,
            lt.points_change,
            lt.running_points_balance

        FROM {{ ref('loyalty_transactions') }} lt
        LEFT JOIN {{ ref('dim_customers') }} dc ON lt.customer_id = dc.customer_id
        LEFT JOIN {{ ref('customer_loyalty_junk') }} clj
            ON lt.transaction_type = clj.transaction_type
           AND lt.order_source_type = clj.order_source_type
           AND lt.points_activity_tier = clj.points_activity_tier
           AND lt.customer_point_status = clj.customer_point_status;
