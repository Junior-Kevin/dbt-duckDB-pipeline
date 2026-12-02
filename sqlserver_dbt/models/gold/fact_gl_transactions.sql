{{ config(
    post_hook=[
        "CREATE NONCLUSTERED INDEX [IX_fact_gl_date_store] ON {{ this }} ([transaction_date], [store_key])"
    ]
) }}

SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY glt.transaction_date, glt.transaction_id, glt.gl_transaction_key
            )) AS gl_transaction_sk,
            glt.transaction_id,
            glt.gl_transaction_key,
            ISNULL(ds.store_key, -1) AS store_key,
            ISNULL(da.account_key, -1) AS account_key,
            glt.transaction_date,
            glt.transaction_type,
            glt.amount,
            glt.signed_amount_debit_view,
            glt.signed_amount_credit_view

        FROM {{ ref('gl_transactions') }} glt
        LEFT JOIN {{ ref('dim_store_bridge') }} ds ON glt.store_id = ds.store_id
        LEFT JOIN {{ ref('dim_account') }} da ON glt.account_code = da.account_code;
