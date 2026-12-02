SELECT
        CAST(supplier_id AS NVARCHAR(50)) AS supplier_id,
        CAST(CASE WHEN valid_from = '2023-13-45' THEN '2016-01-01' ELSE valid_from END AS DATE) AS valid_from,
        CAST(CASE WHEN valid_to = '2023-13-45' THEN '2016-01-01'
                  WHEN valid_to IS NULL THEN GETDATE()
                  ELSE valid_to END AS DATE) AS valid_to,
        CAST(supplier_name AS NVARCHAR(200)) AS supplier_name,
        CAST(COALESCE(contact_person, supplier_name) AS NVARCHAR(200)) AS contact_person,
        -- Strip international prefix to leave local format
        CAST(REPLACE(phone, '+254', '') AS VARCHAR(50)) AS phone,
        -- Replace placeholder 'contact' with supplier initials
        CAST(REPLACE(email, 'contact', LOWER(LEFT(supplier_name, 2))) AS VARCHAR(255)) AS email,
        CAST(payment_terms AS NVARCHAR(100)) AS payment_terms,
        CAST(lead_time_days AS INT) AS lead_time_days,
        CAST(category AS NVARCHAR(100)) AS category,
        CAST(tax_id AS NVARCHAR(50)) AS tax_id

    FROM {{ source('bronze', 'suppliers_raw') }}
    WHERE supplier_id NOT LIKE '%DUP';
