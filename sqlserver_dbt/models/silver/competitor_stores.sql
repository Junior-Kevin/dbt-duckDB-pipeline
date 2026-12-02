WITH source_data AS (
        SELECT
            NULLIF(TRIM(competitor_store_id), '')  AS competitor_store_id,
            NULLIF(TRIM(competitor_id), '')        AS competitor_id,
            NULLIF(TRIM(location), '')             AS location,
            NULLIF(TRIM(county), '')               AS county,
            UPPER(NULLIF(TRIM(size_category), '')) AS size_category,
            -- Keep only the first row per competitor_store_id
            ROW_NUMBER() OVER (
                PARTITION BY NULLIF(TRIM(competitor_store_id), '')
                ORDER BY competitor_id, location, county
            ) AS row_num
        FROM {{ source('bronze', 'competitor_stores_raw') }}
    )
    SELECT
        CAST(competitor_store_id AS NVARCHAR(50))  AS competitor_store_id,
        CAST(competitor_id       AS NVARCHAR(50))  AS competitor_id,
        CAST(location            AS NVARCHAR(200)) AS location,
        CAST(county              AS NVARCHAR(100)) AS county,
        CAST(CASE size_category
            WHEN 'SMALL'  THEN 'Small'
            WHEN 'MEDIUM' THEN 'Medium'
            WHEN 'LARGE'  THEN 'Large'
            ELSE 'Unknown'
        END AS NVARCHAR(20)) AS size_category,
        CAST(CASE
            WHEN competitor_id IS NULL THEN 'Missing competitor ID'
            WHEN size_category NOT IN ('SMALL','MEDIUM','LARGE') OR size_category IS NULL
                THEN 'Invalid size category'
         ELSE 'Valid'
        END AS NVARCHAR(50)) AS quality_flag,
        SYSDATETIME() AS etl_load_date,
        CAST('bronze.competitor_stores_raw' AS NVARCHAR(100)) AS etl_source

    FROM source_data
    WHERE row_num = 1
      AND competitor_store_id IS NOT NULL;
