SELECT
        ROW_NUMBER() OVER (ORDER BY store_id, valid_from) AS store_key,
        CAST(store_id AS NVARCHAR(50)) AS store_id,
        CAST(CASE WHEN valid_from IS NULL THEN GETDATE()
                  WHEN valid_from = '2023-13-45' THEN '2023-12-25'
                  ELSE valid_from END AS DATE) AS valid_from,
        CAST(CASE WHEN valid_to IS NULL THEN GETDATE()
                  WHEN valid_to = '2023-13-45' THEN '2023-12-25'
                  ELSE valid_to END AS DATE) AS valid_to,
        -- Replace brand prefix with short form
        TRIM(CAST(REPLACE(store_name, 'Blue Canopy', '') AS NVARCHAR(200))) AS store_name,
        CAST(county AS NVARCHAR(100)) AS county,
        -- Extract the town portion from the cleaned store name
        CAST(SUBSTRING(REPLACE(store_name, 'Blue Canopy', 'bc_'), 4, 20) AS NVARCHAR(50)) AS town,
        CAST(COALESCE(format, LAG(format) OVER (ORDER BY store_id)) AS NVARCHAR(50)) AS format,
        CAST(size_sqm AS INT) AS size_sqm,
        CAST(CASE WHEN opening_date = '2023-13-45' THEN '2023-12-25' ELSE opening_date END AS DATE) AS opening_date,
        CAST(CASE WHEN closing_date IS NULL THEN GETDATE()
                  WHEN closing_date = '2023-13-45' THEN '2023-12-25'
                  ELSE closing_date END AS DATE) AS closing_date,
        CAST(CASE WHEN is_active = 'TRUE' THEN 1 ELSE 0 END AS BIT) AS is_active

    FROM {{ source('bronze', 'stores_raw') }}
    WHERE store_id NOT LIKE '%DUP';
