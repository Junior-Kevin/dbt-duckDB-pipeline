WITH receipts AS (
    SELECT
                po_number, product_id,
                SUM(quantity_received) AS total_quantity_received,
                SUM(CASE WHEN has_quality_issue = 0 THEN quantity_received ELSE 0 END) AS total_good_quantity_received,
                SUM(CASE WHEN has_quality_issue = 1 THEN quantity_received ELSE 0 END) AS total_issue_quantity_received,
                MIN(receipt_date) AS first_receipt_date,
                MAX(receipt_date) AS last_receipt_date,
                COUNT(DISTINCT receipt_id) AS number_of_batches
            FROM {{ ref('goods_receipts') }}
            GROUP BY po_number, product_id
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (
                ORDER BY po.order_date, pol.po_number, pol.line_number
            )) AS purchase_orders_sk,
            pol.po_number,
            pb.product_key,
            sb.supplier_key,
            po.order_date,
            r.first_receipt_date,
            r.last_receipt_date,
            pol.line_number,
            pol.quantity_ordered,
            pol.unit_price_kes,
            pol.line_total_kes,
            pol.landed_cost_kes,
            pol.estimated_vat_kes,
            ISNULL(r.total_quantity_received, 0) AS total_quantity_received,
            ISNULL(r.total_good_quantity_received, 0) AS total_good_quantity_received,
            ISNULL(r.total_issue_quantity_received, 0) AS total_issue_quantity_received,
            ISNULL(r.number_of_batches, 0) AS number_of_batches,
            CASE WHEN pol.quantity_ordered - ISNULL(r.total_quantity_received, 0) < 0 THEN 0
                ELSE pol.quantity_ordered - ISNULL(r.total_quantity_received, 0) END AS quantity_outstanding,
            CASE WHEN ISNULL(r.total_quantity_received, 0) > pol.quantity_ordered
                THEN ISNULL(r.total_quantity_received, 0) - pol.quantity_ordered ELSE 0 END AS quantity_over_received,
            CASE
                WHEN ISNULL(r.total_quantity_received, 0) = 0 THEN 'Not Received'
                WHEN r.total_quantity_received > pol.quantity_ordered THEN 'Over Received'
                WHEN r.total_quantity_received = pol.quantity_ordered THEN 'Fully Received'
                ELSE 'Partially Received'
            END AS fulfillment_status,
            GETDATE() AS etl_load_date,
            CONVERT(NVARCHAR(100), N'gold.fact_purchase_order_fulfillment') AS etl_source

        FROM {{ ref('purchase_order_lines') }} pol
        LEFT JOIN {{ ref('purchase_orders') }} po ON pol.po_number = po.purchase_order_key
        LEFT JOIN receipts r ON pol.po_number = r.po_number AND pol.product_id = r.product_id
        LEFT JOIN {{ ref('dim_product_bridge') }} pb ON pol.product_id = pb.product_id
        LEFT JOIN {{ ref('dim_supplier_bridge') }} sb ON po.supplier_id = sb.supplier_id;
