SELECT
            gc.county_key,
            e.county,
			gc.latitude,
			gc.longitude,
            e.[date],
            e.month_start_date,
            e.gdp_growth_pct,
            e.inflation_pct,
            e.unemployment_pct,
            e.consumer_confidence,
            e.retail_sales_index,
            e.fuel_price_kes,
            e.usd_kes_rate,
            e.real_retail_sales_index,
            e.economic_health_score,
            gc.population,
            gc.avg_income_kes

        FROM {{ ref('economic') }} e
        LEFT JOIN {{ ref('gis_counties') }} gc ON e.county = gc.county;
