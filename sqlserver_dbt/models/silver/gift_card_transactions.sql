WITH cards AS (
        SELECT
            -- Rank rows per card by date to identify the first 'issue'
            ROW_NUMBER() OVER (PARTITION BY card_number ORDER BY CAST([date] AS DATE)) AS flag,
            transaction_id, card_number,
            CAST([date] AS DATE) AS d,
            ABS(CAST(amount AS DECIMAL(18,2))) AS amount,
            LOWER(LTRIM(RTRIM([type]))) AS type,
            linked_transaction_id
        FROM {{ source('bronze', 'gift_card_transactions_raw') }}
    )
    SELECT
        CAST(transaction_id AS NVARCHAR(50)) AS transaction_id,
        CAST(card_number    AS NVARCHAR(50)) AS card_number,
        d AS [date],
        CAST(CASE
            WHEN (CASE WHEN flag = 1 AND type = 'issue' THEN 'issue'
                       WHEN flag != 1 AND type = 'issue' THEN 'top_up'
                       ELSE 'redeem' END) = 'redeem' THEN amount * -1
            ELSE amount END AS DECIMAL(18,2)) AS amount,
        CAST(CASE WHEN flag = 1 AND type = 'issue' THEN 'issue'
                  WHEN flag != 1 AND type = 'issue' THEN 'top_up'
                  ELSE 'redeem' END AS VARCHAR(20)) AS [type],
        CAST(linked_transaction_id AS NVARCHAR(50)) AS linked_transaction_id

    FROM cards;
