{{ config(
    post_hook=[
        "CREATE NONCLUSTERED INDEX [IX_fact_inventory_snapshot_date] ON {{ this }} ([snapshot_date], [store_key], [product_key])"
    ]
) }}

SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY snap.snapshot_date, snap.store_id, snap.product_id
            )) AS inventory_snapshot_sk,
            ISNULL(ds.store_key, -1) AS store_key,
            ISNULL(pb.product_key, -1) AS product_key,
            snap.snapshot_date,
            snap.on_hand_quantity,
            snap.reorder_point,
            snap.safety_stock,
            snap.on_hand_quantity - snap.reorder_point AS units_above_reorder,
            snap.on_hand_quantity - snap.safety_stock AS units_above_safety,
            CONVERT(DECIMAL(9,2), CASE
                WHEN snap.safety_stock = 0 THEN NULL
                WHEN snap.on_hand_quantity * 100.0 / snap.safety_stock > 999 THEN 999
                ELSE snap.on_hand_quantity * 100.0 / snap.safety_stock
            END) AS pct_of_safety_stock,
            CONVERT(VARCHAR(30), CASE
                WHEN snap.on_hand_quantity < 0 THEN 'Negative Stock'
                WHEN snap.on_hand_quantity = 0 THEN 'Out of Stock'
                WHEN snap.on_hand_quantity < snap.safety_stock THEN 'Below Safety Stock'
                WHEN snap.on_hand_quantity < snap.reorder_point THEN 'Below Reorder Point'
                ELSE 'Healthy'
            END) AS stock_status,
            CONVERT(VARCHAR(50), snap.quality_flag) AS quality_flag

        FROM {{ ref('inventory_snapshots') }} snap
        LEFT JOIN {{ ref('dim_store_bridge') }} ds ON snap.store_id = ds.store_id
        LEFT JOIN {{ ref('dim_product_bridge') }} pb ON snap.product_id = pb.product_id;
