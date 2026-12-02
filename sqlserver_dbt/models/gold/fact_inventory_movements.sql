{{ config(
    post_hook=[
        "CREATE NONCLUSTERED INDEX [IX_fact_inventory_movement_date] ON {{ this }} ([movement_date], [store_key], [product_key])"
    ]
) }}

SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY mv.movement_date, mv.movement_id
            )) AS inventory_movement_sk,
            mv.inventory_movement_key,
            mv.movement_id,
            ISNULL(ds.store_key, -1) AS store_key,
            ISNULL(pb.product_key, -1) AS product_key,
            ISNULL(mt.movement_type_key, 9) AS movement_type_key,
            mv.movement_date,
            mv.movement_type,
            mv.quantity AS quantity_signed,
            mv.quantity_absolute,
            mv.unit_cost_kes,
            mv.movement_value_kes,
            mv.running_quantity,
            mv.cumulative_sum_by_product,
            mv.moving_sum_3_transactions,
            CONVERT(VARCHAR(20), CASE
                WHEN mv.running_quantity < 0 THEN 'Negative'
                WHEN mv.running_quantity = 0 THEN 'Zero'
                ELSE 'Positive'
            END) AS balance_state,
            mv.inventory_status,
            mv.demand_velocity,
            mv.sign_validation_flag,
            mv.quality_flag

        FROM {{ ref('inventory_movements') }} mv
        LEFT JOIN {{ ref('dim_store_bridge') }} ds ON mv.store_id = ds.store_id
        LEFT JOIN {{ ref('dim_product_bridge') }} pb ON mv.product_id = pb.product_id
        LEFT JOIN {{ ref('dim_inventory_movement_type') }} mt ON mv.movement_type = mt.movement_type;
