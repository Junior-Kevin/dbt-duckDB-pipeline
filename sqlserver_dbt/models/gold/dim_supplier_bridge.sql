{{ config(
    post_hook=[
        "CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_supplier_bridge_supplier_id] ON {{ this }} ([supplier_id])"
    ]
) }}

SELECT CONVERT(INT, ROW_NUMBER() OVER (ORDER BY supplier_id)) AS supplier_key, supplier_id

        FROM (SELECT DISTINCT supplier_id FROM {{ ref('suppliers') }} WHERE supplier_id IS NOT NULL) s;
