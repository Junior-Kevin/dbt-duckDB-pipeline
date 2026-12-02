SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY pp.promotion_id, pp.product_id)) AS promo_factless_fact_key,
            dp.promotion_key,
            pb.product_key

        FROM {{ ref('promotion_products') }} pp
        LEFT JOIN {{ ref('dim_promotions') }} dp ON pp.promotion_id = dp.promotion_id
        LEFT JOIN {{ ref('dim_product_bridge') }} pb ON pp.product_id = pb.product_id;
