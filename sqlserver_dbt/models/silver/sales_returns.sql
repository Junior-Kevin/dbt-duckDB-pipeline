SELECT
        CAST(return_id AS NVARCHAR(50)) AS return_id,
        CAST(original_transaction_id AS NVARCHAR(50)) AS original_transaction_id,
        CAST(product_id AS NVARCHAR(50)) AS product_id,
        return_date,
        quantity_returned,
        refund_amount,
        CAST(return_reason AS NVARCHAR(200)) AS return_reason,
        CAST('POS' AS VARCHAR(20)) AS source_channel

    FROM {{ ref('pos_returns') }}

    UNION ALL

    SELECT
        CAST(return_id AS NVARCHAR(50)),
        CAST(original_transaction_id AS NVARCHAR(50)),
        CAST(product_id AS NVARCHAR(50)),
        return_date,
        quantity_returned,
        refund_amount,
        CAST(return_reason AS NVARCHAR(200)),
        CAST('E-Commerce' AS VARCHAR(20))
    FROM {{ ref('ecomerce_returns') }};
