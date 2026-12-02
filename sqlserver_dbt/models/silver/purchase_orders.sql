WITH base AS (
        SELECT
            po_number,
            CAST(CASE WHEN order_date = '2023-13-45' THEN '2022-10-15' ELSE order_date END AS DATE) AS order_date,
            CASE WHEN supplier_id LIKE '%-DUP%' THEN LEFT(supplier_id, CHARINDEX('-DUP', supplier_id) - 1) ELSE supplier_id END AS supplier_id_clean,
            CAST(CASE WHEN expected_delivery_date = '2023-13-45' THEN '2022-10-15' ELSE expected_delivery_date END AS DATE) AS expected_delivery_date,
            status,
            CAST(ABS(TRY_CAST(total_amount AS DECIMAL(18,2))) AS DECIMAL(18,2)) AS total_amount_kes
        FROM {{ source('bronze', 'purchase_orders_raw') }}
        WHERE po_number IS NOT NULL
    ),
    calculated AS (
        SELECT
            *,
            LEFT(po_number, 2) AS po_prefix,
            TRY_CAST(RIGHT(po_number, 8) AS INT) AS po_sequence_number,
            YEAR(order_date)  AS order_year,
            MONTH(order_date) AS order_month,
            DATEPART(QUARTER, order_date) AS order_quarter,
            FORMAT(order_date, 'yyyy-MM') AS order_year_month,
            DATEDIFF(DAY, order_date, expected_delivery_date) AS expected_lead_time_days,
            CASE WHEN status = 'Closed' THEN 'Completed'
                 WHEN status = 'Open' THEN 'In Progress'
                 WHEN status = 'Cancelled' THEN 'Cancelled'
                 ELSE 'Unknown' END AS status_category,
            DATEDIFF(DAY, order_date, GETDATE()) AS days_since_order,
            CASE
                WHEN total_amount_kes <= 0 THEN 'Invalid total amount'
                WHEN order_date > expected_delivery_date THEN 'Order date after expected delivery'
                WHEN order_date IS NULL THEN 'Missing order date'
                WHEN expected_delivery_date IS NULL THEN 'Missing expected delivery date'
                WHEN supplier_id_clean IS NULL OR supplier_id_clean = '' THEN 'Missing supplier'
                WHEN status NOT IN ('Closed','Open','Cancelled') THEN 'Invalid status'
                ELSE 'Valid' END AS quality_flag
        FROM base
    )
    SELECT
        CAST(po_number AS NVARCHAR(50)) AS purchase_order_key,
        CAST(supplier_id_clean AS NVARCHAR(50)) AS supplier_id,
        CAST(status AS NVARCHAR(20)) AS status,
        CAST(status_category AS VARCHAR(30)) AS status_category,
        order_date, expected_delivery_date, total_amount_kes,
        order_year, order_month, order_quarter,
        CAST(order_year_month AS VARCHAR(7)) AS order_year_month,
        expected_lead_time_days, days_since_order,
        CAST(po_prefix AS VARCHAR(10)) AS po_prefix,
        po_sequence_number,
        CAST(CASE
            WHEN status = 'Open' AND DATEDIFF(DAY, order_date, GETDATE()) > 30 THEN 'OVERDUE - Review'
            WHEN status = 'Open' AND DATEDIFF(DAY, order_date, GETDATE()) > 14 THEN 'Pending - Follow up'
            WHEN status = 'Cancelled' THEN 'Cancelled - Investigate'
            WHEN status = 'Closed' THEN 'Complete'
            ELSE 'Normal' END AS VARCHAR(30)) AS action_priority,
        CAST(quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.purchase_orders_raw' AS NVARCHAR(100)) AS etl_source

    FROM calculated
    WHERE order_date IS NOT NULL AND po_number NOT LIKE '%DUP';
