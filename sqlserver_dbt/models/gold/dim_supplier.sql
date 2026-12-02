{{ config(
    post_hook=[
        "CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_supplier_supplier_key] ON {{ this }} ([supplier_key])"
    ]
) }}

WITH current_supplier_version AS (
            SELECT
                s.*,
                ROW_NUMBER() OVER (
                    PARTITION BY s.supplier_id
                    ORDER BY s.valid_from DESC, s.valid_to DESC, s.supplier_name
                ) AS version_rank
            FROM {{ ref('suppliers') }} s
        )
        SELECT
            sb.supplier_key,
            s.supplier_id, s.valid_from, s.valid_to, s.supplier_name,
            s.contact_person, s.phone, s.email, s.payment_terms, s.lead_time_days,
            s.category, s.tax_id

        FROM current_supplier_version s
        INNER JOIN {{ ref('dim_supplier_bridge') }} sb ON s.supplier_id = sb.supplier_id
        WHERE s.version_rank = 1;
