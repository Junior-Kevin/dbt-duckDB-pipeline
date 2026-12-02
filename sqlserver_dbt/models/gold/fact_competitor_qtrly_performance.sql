SELECT
            cq.comp_qtr_key,
            dc.competitor_key,
            cq.competitor_store_id,
            gl.location_id,
            bc.county_key,
            cs.size_category,
            cq.quarter,
            cq.revenue_kes,
            cq.market_share_pct

        FROM {{ ref('competitor_quarterly') }} cq
        LEFT JOIN {{ ref('competitor_stores') }} cs
            ON cq.competitor_store_id = cs.competitor_store_id
        LEFT JOIN {{ ref('dim_competitors') }} dc
            ON cq.competitor_id = dc.competitor_id
        LEFT JOIN {{ ref('bridge_counties') }} bc
            ON cs.county = bc.county
        LEFT JOIN (
            SELECT county, town, MIN(location_id) AS location_id
            FROM {{ ref('gis_locations') }}
            GROUP BY county, town
        ) gl ON cs.county = gl.county AND cs.location = gl.town;
