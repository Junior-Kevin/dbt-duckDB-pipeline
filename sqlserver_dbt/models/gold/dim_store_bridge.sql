{{ config(
    post_hook=[
        "CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_store_bridge_store_id] ON {{ this }} ([store_id])"
    ]
) }}

SELECT CONVERT(INT, ROW_NUMBER() OVER (ORDER BY store_id)) AS store_key, store_id

        FROM (SELECT DISTINCT store_id FROM {{ ref('stores') }} WHERE store_id IS NOT NULL) s;
