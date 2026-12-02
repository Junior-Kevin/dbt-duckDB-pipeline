SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY competitor_id)) AS competitor_key,
            competitor_id, competitor_name

        FROM {{ ref('competitors') }};
