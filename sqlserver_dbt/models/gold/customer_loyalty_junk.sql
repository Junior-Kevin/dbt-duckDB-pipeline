SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY transaction_type, order_source_type, points_activity_tier, customer_point_status
            )) AS customer_loyalty_junk,
            transaction_type, order_source_type, points_activity_tier, customer_point_status

        FROM (
            SELECT DISTINCT transaction_type, order_source_type, points_activity_tier, customer_point_status
            FROM {{ ref('loyalty_transactions') }}
        ) loyalty_combinations;
