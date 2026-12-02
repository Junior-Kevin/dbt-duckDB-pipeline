SELECT
        CAST(card_number AS NVARCHAR(50)) AS card_number,
        CAST(customer_id AS NVARCHAR(50)) AS customer_id,
        CAST(issue_date  AS DATE) AS issue_date,
        CAST(expiry_date AS DATE) AS expiry_date,
        CAST(initial_balance AS DECIMAL(18,2)) AS initial_balance,
        CAST(current_balance AS DECIMAL(18,2)) AS current_balance,
        CAST(REPLACE(transaction_ids, '"', '') AS NVARCHAR(MAX)) AS transactions

    FROM {{ source('bronze', 'gift_cards_raw') }};
