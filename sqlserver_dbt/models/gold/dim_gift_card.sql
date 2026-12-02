WITH gift_cards AS (
    SELECT
                gc.*,
                CASE
                    WHEN gc.current_balance <= 0 THEN 'Fully Redeemed'
                    WHEN gc.expiry_date < CONVERT(DATE, GETDATE()) THEN 'Expired'
                    WHEN gc.issue_date > CONVERT(DATE, GETDATE()) THEN 'Not Yet Issued'
                    ELSE 'Active'
                END AS card_status
            FROM {{ ref('gift_cards') }} gc
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY gc.card_number)) AS gift_card_sk,
            gc.card_number,
            dc.customer_key,
            gc.customer_id,
            gc.issue_date,
            gc.expiry_date,
            gc.initial_balance,
            gc.current_balance,
            gc.card_status,
            CASE WHEN gc.card_status IN ('Fully Redeemed', 'Expired') THEN 'Closed' ELSE 'Open' END AS card_status_category,
            DATEDIFF(DAY, gc.issue_date, gc.expiry_date) AS card_validity_days,
            DATEDIFF(DAY, gc.issue_date, CONVERT(DATE, GETDATE())) AS card_age_days,
            gc.initial_balance - gc.current_balance AS balance_consumed,
            CONVERT(DECIMAL(9,2), CASE WHEN gc.initial_balance = 0 THEN 0
                ELSE (gc.initial_balance - gc.current_balance) * 100.0 / gc.initial_balance END) AS pct_balance_consumed,
            GETDATE() AS etl_load_date,
            CONVERT(NVARCHAR(100), N'gold.dim_gift_card') AS etl_source

        FROM gift_cards gc
        LEFT JOIN {{ ref('dim_customers') }} dc ON gc.customer_id = dc.customer_id;
