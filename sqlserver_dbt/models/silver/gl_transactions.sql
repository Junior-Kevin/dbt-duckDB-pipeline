WITH base AS (
        SELECT
            transaction_id, account_code,
            CAST([date] AS DATE) AS transaction_date,
            CAST(amount AS DECIMAL(18,2)) AS amount,
            LOWER([type]) AS transaction_type,
            CASE WHEN store_id LIKE '%-DUP%'
                 THEN LEFT(store_id, CHARINDEX('-DUP', store_id) - 1)
                 ELSE store_id END AS store_id
        FROM {{ source('bronze', 'gl_transactions_raw') }}
        WHERE transaction_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            transaction_id, account_code,
            -- Account code format is "NNNN-Account Name"
            LEFT(account_code, CHARINDEX('-', account_code) - 1) AS account_number,
            RIGHT(account_code, LEN(account_code) - CHARINDEX('-', account_code)) AS account_name,
            store_id, transaction_date,
            YEAR(transaction_date)  AS transaction_year,
            MONTH(transaction_date) AS transaction_month,
            DATEPART(QUARTER, transaction_date) AS transaction_quarter,
            FORMAT(transaction_date, 'yyyy-MM') AS transaction_year_month,
            amount, transaction_type,
            -- Two signed views: from debit and credit perspectives
            CASE WHEN transaction_type = 'debit'  THEN amount
                 WHEN transaction_type = 'credit' THEN -amount ELSE 0 END AS signed_amount_debit_view,
            CASE WHEN transaction_type = 'credit' THEN amount
                 WHEN transaction_type = 'debit'  THEN -amount ELSE 0 END AS signed_amount_credit_view,
            -- Account category inferred from first digit of account code
            CASE
                WHEN LEFT(account_code, 1) = '1' THEN 'Assets'
                WHEN LEFT(account_code, 1) = '2' THEN 'Liabilities'
                WHEN LEFT(account_code, 1) = '3' THEN 'Equity'
                WHEN LEFT(account_code, 1) = '4' THEN 'Revenue'
                WHEN LEFT(account_code, 1) = '5' THEN 'Cost of Goods Sold'
                WHEN LEFT(account_code, 1) = '6' THEN 'Operating Expenses'
                WHEN LEFT(account_code, 1) = '7' THEN 'Other Income/Expense'
                ELSE 'Other' END AS account_category,
            CASE
                WHEN amount <= 0 THEN 'Invalid amount'
                WHEN transaction_type NOT IN ('debit', 'credit') THEN 'Invalid transaction type'
                WHEN store_id IS NULL THEN 'Missing store'
                WHEN account_code IS NULL THEN 'Missing account'
                ELSE 'Valid' END AS quality_flag
        FROM base
    )
    SELECT
        CAST(transaction_id AS NVARCHAR(50)) AS gl_transaction_key,
        CAST(transaction_id AS NVARCHAR(50)) AS transaction_id,
        CAST(account_code   AS NVARCHAR(50)) AS account_code,
        CAST(account_number AS NVARCHAR(20)) AS account_number,
        CAST(account_name   AS NVARCHAR(100)) AS account_name,
        CAST(account_category AS VARCHAR(50)) AS account_category,
        CAST(store_id       AS NVARCHAR(50)) AS store_id,
        transaction_date,
        CAST(transaction_type AS VARCHAR(20)) AS transaction_type,
        amount, signed_amount_debit_view, signed_amount_credit_view,
        transaction_year, transaction_month, transaction_quarter,
        CAST(transaction_year_month AS VARCHAR(7)) AS transaction_year_month,
        CAST(quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.gl_transactions_raw' AS NVARCHAR(100)) AS etl_source

    FROM cleaned
    WHERE quality_flag = 'Valid';
