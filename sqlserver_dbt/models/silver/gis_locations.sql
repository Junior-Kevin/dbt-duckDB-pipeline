SELECT
        CAST(location_id AS NVARCHAR(50)) AS location_id,
        CAST(county AS NVARCHAR(100)) AS county,
        CAST(town AS NVARCHAR(100)) AS town,
        CAST(location_name AS NVARCHAR(200)) AS location_name,
        CAST(location_type AS NVARCHAR(50)) AS location_type,
        CAST(latitude AS DECIMAL(9,6)) AS latitude,
        CAST(longitude AS DECIMAL(9,6)) AS longitude,
        CAST(accessibility_score AS DECIMAL(9,4)) AS accessibility_score

    FROM {{ source('bronze', 'gis_locations_raw') }};
