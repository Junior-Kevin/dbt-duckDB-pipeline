WITH accounts AS (
    SELECT DISTINCT account_code, account_number, account_name, account_category
            FROM {{ ref('gl_transactions') }}
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY account_number, account_code)) AS account_key,
            account_code, account_number, account_name, account_category,
            CASE
                WHEN account_category IN ('Assets', 'Liabilities', 'Equity') THEN 'Balance Sheet'
                WHEN account_category IN ('Revenue', 'Operating Expenses', 'Cost of Sales') THEN 'Income Statement'
                ELSE 'Other'
            END AS statement_section,
            CASE
                WHEN account_category IN ('Assets', 'Operating Expenses', 'Cost of Sales') THEN 1
                WHEN account_category IN ('Liabilities', 'Equity', 'Revenue') THEN -1
                ELSE 1
            END AS normal_balance_sign,
            GETDATE() AS etl_load_date,
            CONVERT(NVARCHAR(100), N'gold.dim_account') AS etl_source

        FROM accounts
        UNION ALL
        SELECT -1, 'UNKNOWN', 0, 'Unknown Account', 'Unknown', 'Other', 1,
               GETDATE(), CONVERT(NVARCHAR(100), N'gold.dim_account');
