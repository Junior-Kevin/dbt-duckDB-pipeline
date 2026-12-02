SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY gct.date, gct.transaction_id
            )) AS gift_card_transaction_sk,
            gct.transaction_id AS gift_card_transaction_id,
            ISNULL(gc.gift_card_sk, -1) AS gift_card_sk,
            ISNULL(gc.customer_key, -1) AS customer_key,
            ISNULL(gt.gift_card_type_key, -1) AS gift_card_type_key,
            gct.date AS transaction_date,
            gct.linked_transaction_id,
            gct.type AS transaction_type,
            gct.amount

        FROM {{ ref('gift_card_transactions') }} gct
        LEFT JOIN {{ ref('dim_gift_card') }} gc ON gct.card_number = gc.card_number
        LEFT JOIN {{ ref('dim_gift_card_type') }} gt ON gct.type = gt.transaction_type;
