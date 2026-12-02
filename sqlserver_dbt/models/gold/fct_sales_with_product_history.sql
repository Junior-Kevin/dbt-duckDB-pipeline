{{ config(materialized='view') }}

select
    sales.sales_sk,
    sales.transaction_id,
    sales.store_key,
    sales.customer_key,
    sales.cashier_key,
    sales.product_key,
    product.product_version_key,
    product.product_id,
    product.product_name,
    product.brand,
    product.category,
    product.subcategory,
    product.supplier_id,
    sales.supplier_key,
    sales.sales_junk_key,
    sales.delivery_fee,
    sales.transaction_date,
    sales.transaction_time,
    sales.line_number,
    sales.quantity,
    sales.unit_price_kes,
    sales.discount_rate,
    sales.discount_amount_kes,
    sales.unit_price_after_discount_kes,
    sales.line_total,
    sales.unit_cost_kes,
    sales.return_date,
    sales.quantity_returned,
    sales.refund_amount,
    sales.net_quantity,
    sales.net_sales
from {{ ref('fact_sales') }} as sales
left join {{ ref('dim_product_history') }} as product
    on sales.product_version_key = product.product_version_key
