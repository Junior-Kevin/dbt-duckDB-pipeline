{{ config(
    post_hook=[
        "CREATE NONCLUSTERED INDEX [IX_fact_sales_transaction] ON {{ this }} ([transaction_id])",
        "CREATE NONCLUSTERED INDEX [IX_fact_sales_date_store] ON {{ this }} ([transaction_date], [store_key])"
    ]
) }}

WITH pos_line_items AS (
    SELECT
                pli.pos_line_key, pli.transaction_id, pt.store_id, pt.customer_id,
                pt.cashier_id, pli.product_id, pt.payment_method,
                pt.transaction_date, pt.transaction_time, pli.line_number,
                pli.quantity, pli.unit_price_kes, pli.discount_rate,
                pli.effective_unit_price_kes, pli.discount_amount_kes, pli.line_total
            FROM {{ ref('pos_line_items') }} pli
            LEFT JOIN {{ ref('pos_transactions') }} pt ON pli.transaction_id = pt.transaction_id
        ),
        pos_versioned AS (
            SELECT
                ROW_NUMBER() OVER (PARTITION BY li.pos_line_key ORDER BY li.transaction_date, p.valid_from DESC) AS version_rank,
                li.*,
                p.supplier_id,
                p.unit_cost_kes,
                ph.product_version_key
            FROM pos_line_items li
            LEFT JOIN {{ ref('products') }} p
                ON li.product_id = p.product_id
               AND li.transaction_date >= p.valid_from
               AND (p.valid_to IS NULL OR li.transaction_date <= p.valid_to)
            LEFT JOIN {{ ref('dim_product_history') }} ph
                ON li.product_id = ph.product_id
               AND li.transaction_date >= ph.valid_from
               AND (ph.valid_to IS NULL OR li.transaction_date <= ph.valid_to)
        ),
        pos_sales AS (
            SELECT
                li.transaction_id,
                sb.store_key,
                dc.customer_key,
                eb.employee_key AS cashier_key,
                li.product_id,
                li.product_version_key,
                pb.product_key,
                sup.supplier_key,
                CONVERT(NVARCHAR(100), N'on_counter') AS delivery_address,
                li.payment_method,
                CONVERT(VARCHAR(30), 'delivered') AS order_status,
                CONVERT(DECIMAL(18,2), 0) AS delivery_fee,
                li.transaction_date,
                li.transaction_time,
                CONVERT(NVARCHAR(50), li.line_number) AS line_number,
                li.quantity,
                li.unit_price_kes,
                li.discount_rate,
                li.discount_amount_kes,
                li.effective_unit_price_kes AS unit_price_after_discount_kes,
                li.line_total,
                li.unit_cost_kes
            FROM pos_versioned li
            LEFT JOIN {{ ref('dim_store_bridge') }} sb ON li.store_id = sb.store_id
            LEFT JOIN {{ ref('dim_customers') }} dc ON li.customer_id = dc.customer_id
            LEFT JOIN {{ ref('dim_employee_bridge') }} eb ON li.cashier_id = eb.employee_id
            LEFT JOIN {{ ref('dim_product_bridge') }} pb ON li.product_id = pb.product_id
            LEFT JOIN {{ ref('dim_supplier_bridge') }} sup ON li.supplier_id = sup.supplier_id
            WHERE li.version_rank = 1
        ),
        ecom_versioned AS (
            SELECT
                ROW_NUMBER() OVER (
                    PARTITION BY ol.order_line_key
                    ORDER BY eo.order_date, ol.order_id, ol.line_number, p.valid_from DESC
                ) AS version_rank,
                ol.order_id, ol.line_number, ol.product_id, ol.quantity,
                ol.unit_price_kes, ol.discount_rate, ol.discount_amount_kes,
                ol.unit_price_after_discount_kes, ol.line_total_kes,
                eo.customer_id, eo.order_date, eo.order_time, eo.delivery_address,
                eo.delivery_fee, eo.payment_method, eo.order_status,
                p.supplier_id, p.unit_cost_kes,
                ph.product_version_key
            FROM {{ ref('ecommerce_order_lines') }} ol
            LEFT JOIN {{ ref('ecommerce_orders') }} eo ON ol.order_id = eo.order_id
            LEFT JOIN {{ ref('products') }} p
                ON ol.product_id = p.product_id
               AND eo.order_date >= p.valid_from
               AND (p.valid_to IS NULL OR eo.order_date <= p.valid_to)
            LEFT JOIN {{ ref('dim_product_history') }} ph
                ON ol.product_id = ph.product_id
               AND eo.order_date >= ph.valid_from
               AND (ph.valid_to IS NULL OR eo.order_date <= ph.valid_to)
        ),
        ecom_sales AS (
            SELECT
                e.order_id AS transaction_id,
                CONVERT(INT, NULL) AS store_key,
                dc.customer_key,
                CONVERT(INT, NULL) AS cashier_key,
                e.product_id,
                e.product_version_key,
                pb.product_key,
                sup.supplier_key,
                e.delivery_address,
                e.payment_method,
                e.order_status,
                e.delivery_fee,
                e.order_date AS transaction_date,
                e.order_time AS transaction_time,
                CONVERT(NVARCHAR(50), e.line_number) AS line_number,
                e.quantity,
                e.unit_price_kes,
                e.discount_rate,
                e.discount_amount_kes,
                e.unit_price_after_discount_kes,
                e.line_total_kes AS line_total,
                e.unit_cost_kes
            FROM ecom_versioned e
            LEFT JOIN {{ ref('dim_customers') }} dc ON e.customer_id = dc.customer_id
            LEFT JOIN {{ ref('dim_product_bridge') }} pb ON e.product_id = pb.product_id
            LEFT JOIN {{ ref('dim_supplier_bridge') }} sup ON e.supplier_id = sup.supplier_id
            WHERE e.version_rank = 1
              AND LOWER(TRIM(e.order_status)) IN ('delivered', 'returned')
        ),
        sales AS (
            SELECT * FROM pos_sales
            UNION ALL
            SELECT * FROM ecom_sales
        ),
        return_rows AS (
            SELECT
                original_transaction_id,
                product_id,
                SUM(quantity_returned) AS quantity_returned,
                SUM(refund_amount) AS refund_amount,
                MAX(return_reason) AS return_reason,
                MAX(return_date) AS return_date
            FROM {{ ref('sales_returns') }}
            GROUP BY original_transaction_id, product_id
        ),
        sales_returns AS (
            SELECT
                CONVERT(INT, ROW_NUMBER() OVER (
                    ORDER BY s.transaction_date, s.transaction_id, s.line_number, s.product_key
                )) AS sales_sk,
                s.transaction_id,
                s.store_key,
                s.customer_key,
                s.cashier_key,
                s.product_id,
                s.product_version_key,
                s.product_key,
                s.supplier_key,
                s.delivery_address,
                s.order_status,
                s.delivery_fee,
                s.payment_method,
                s.transaction_date,
                s.transaction_time,
                s.line_number,
                s.quantity,
                s.unit_price_kes,
                s.discount_rate,
                s.discount_amount_kes,
                s.unit_price_after_discount_kes,
                s.line_total,
                s.unit_cost_kes,
                r.return_date,
                r.quantity_returned,
                r.refund_amount,
                r.return_reason,
                s.quantity - ISNULL(r.quantity_returned, 0) AS net_quantity,
                s.line_total - ISNULL(r.refund_amount, 0) AS net_sales
            FROM sales s
            LEFT JOIN return_rows r
                ON s.transaction_id = r.original_transaction_id
               AND s.product_id = r.product_id
        )
        SELECT
            sr.sales_sk,
            sr.transaction_id,
            sr.store_key,
            sr.customer_key,
            sr.cashier_key,
            sr.product_key,
            sr.product_version_key,
            sr.supplier_key,
            sj.sales_junk_key,
            sr.delivery_fee,
            sr.transaction_date,
            sr.transaction_time,
            sr.line_number,
            sr.quantity,
            sr.unit_price_kes,
            sr.discount_rate,
            sr.discount_amount_kes,
            sr.unit_price_after_discount_kes,
            sr.line_total,
            sr.unit_cost_kes,
            sr.return_date,
            sr.quantity_returned,
            ABS(sr.refund_amount) AS refund_amount,
            sr.net_quantity,
            sr.net_sales

        FROM sales_returns sr
        LEFT JOIN {{ ref('dim_sales_junk') }} sj
            ON ISNULL(sr.payment_method, '') = ISNULL(sj.payment_method, '')
           AND ISNULL(sr.order_status, '') = ISNULL(sj.order_status, '')
           AND ISNULL(sr.return_reason, '') = ISNULL(sj.return_reason, '');
