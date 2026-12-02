WITH current_store_version AS (
            SELECT
                s.*,
                ROW_NUMBER() OVER (
                    PARTITION BY s.store_id
                    ORDER BY s.valid_from DESC, s.valid_to DESC, s.store_name
                ) AS version_rank
            FROM {{ ref('stores') }} s
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY cs.store_id)) AS store_sk,
            sb.store_key,
            cs.store_id, cs.valid_from, cs.valid_to, cs.store_name, cs.county, cs.town,
            cs.format, cs.size_sqm, cs.opening_date, cs.closing_date, cs.is_active

        FROM current_store_version cs
        LEFT JOIN {{ ref('dim_store_bridge') }} sb ON cs.store_id = sb.store_id
        WHERE cs.version_rank = 1;
