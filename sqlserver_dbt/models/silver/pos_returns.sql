SELECT
        CAST(return_id AS NVARCHAR(50)) AS return_id,
        CAST(REPLACE(original_transaction_id, ' ', '') AS NVARCHAR(50)) AS original_transaction_id,
        CAST(CASE WHEN return_date = '2023-13-45' THEN '2023-12-25' ELSE return_date END AS DATE) AS return_date,
        CAST(CASE WHEN product_id LIKE '%DUP' THEN LEFT(product_id, 9) ELSE product_id END AS NVARCHAR(50)) AS product_id,
        CAST(quantity_returned AS INT) AS quantity_returned,
        CAST(refund_amount AS DECIMAL(18,2)) AS refund_amount,
        CAST(return_reason AS NVARCHAR(200)) AS return_reason

    FROM {{ source('bronze', 'returns_raw') }}
    WHERE original_transaction_id LIKE 'TXN%'
      AND return_id NOT LIKE '%DUP';
