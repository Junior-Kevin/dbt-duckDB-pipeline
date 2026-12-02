WITH current_product_version AS (
            SELECT
                p.*,
                ROW_NUMBER() OVER (
                    PARTITION BY p.product_id
                    ORDER BY p.valid_from DESC, p.valid_to DESC, p.product_name
                ) AS version_rank
            FROM {{ ref('products') }} p
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY cp.product_id)) AS product_sk,
            pb.product_key,
            cp.product_id, cp.product_name, cp.pack_size, cp.brand, cp.category, cp.subcategory,
            cp.supplier_id, cp.unit_cost_kes, cp.retail_price_kes, cp.margin_percentage,
            cp.margin_band, cp.introduction_date, cp.valid_from, cp.valid_to,
            cp.discontinued_date, cp.is_active, cp.is_current_version

        FROM current_product_version cp
        LEFT JOIN {{ ref('dim_product_bridge') }} pb ON cp.product_id = pb.product_id
        WHERE cp.version_rank = 1;
