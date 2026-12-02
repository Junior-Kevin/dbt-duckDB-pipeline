SELECT
        ROW_NUMBER() OVER (ORDER BY county) AS county_key,
        CAST(county         AS NVARCHAR(100)) AS county,
        CAST(population     AS INT)           AS population,
        CAST(avg_income_kes AS DECIMAL(18,2)) AS avg_income_kes,
        CAST(latitude       AS DECIMAL(9,6))  AS latitude,
        CAST(longitude      AS DECIMAL(9,6))  AS longitude

    FROM {{ source('bronze', 'gis_counties_raw') }};
