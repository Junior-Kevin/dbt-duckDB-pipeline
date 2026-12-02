WITH main AS (
			SELECT
				product_id,
				product_name,
                CAST(NULLIF(LTRIM(RTRIM(pack_size)), '') AS NVARCHAR(100)) AS pack_size_clean,
				brand, category, subcategory,

				supplier_id AS supplier_id_clean,

				CAST(unit_cost_kes     AS DECIMAL(18,2)) AS unit_cost_kes,
				CAST(retail_price_kes  AS DECIMAL(18,2)) AS retail_price_kes,
				CAST(margin_percentage AS DECIMAL(9,2))  AS margin_percentage,

				CASE
					WHEN CAST(margin_percentage AS DECIMAL(9,2)) < 20 THEN 'low'
					WHEN CAST(margin_percentage AS DECIMAL(9,2)) BETWEEN 20 AND 40 THEN 'medium'
					WHEN CAST(margin_percentage AS DECIMAL(9,2)) > 40 THEN 'high'
				END AS margin_band,

				TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(valid_from)), '')) AS valid_from_clean,
				TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(introduction_date)), '')) AS introduction_date_clean,
				TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(valid_to)), '')) AS valid_to_clean,
				TRY_CONVERT(DATE, NULLIF(LTRIM(RTRIM(discontinued_date)), '')) AS discontinued_date_clean,

				is_active,
				CASE WHEN TRY_CONVERT(
					DATE, NULLIF(LTRIM(RTRIM(valid_to)), '')
				) IS NULL THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS is_current_version

			FROM {{ source('bronze', 'products_raw') }}
		)

		SELECT
			product_id,
			product_name,
			pack_size_clean AS pack_size,
			brand,
			category,
			subcategory,

			supplier_id_clean AS supplier_id,

			unit_cost_kes,
			retail_price_kes,
			margin_percentage,
			margin_band,

			introduction_date_clean AS introduction_date,
			valid_from_clean AS valid_from,
			valid_to_clean AS valid_to,
			discontinued_date_clean AS discontinued_date,
			is_active,
			is_current_version
		FROM main;
