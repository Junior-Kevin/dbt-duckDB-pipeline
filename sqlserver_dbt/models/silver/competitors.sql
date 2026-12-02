SELECT
        CAST(competitor_id   AS NVARCHAR(50))  AS competitor_id,
        CAST(competitor_name AS NVARCHAR(200)) AS competitor_name

    FROM {{ source('bronze', 'competitors_raw') }};
