SELECT county_key, county

        FROM {{ ref('gis_counties') }};
