WITH base AS (
        SELECT
            feedback_id, customer_id,
            CAST(date AS DATE) AS d,
            CAST(rating AS INT) AS rating,
            category
        FROM {{ source('bronze', 'feedback_raw') }}
        WHERE feedback_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            feedback_id,
            -- Strip '-DUP' suffix
            CASE WHEN customer_id LIKE '%-DUP%'
                 THEN LEFT(customer_id, CHARINDEX('-DUP', customer_id) - 1)
                 ELSE customer_id END AS customer_id_clean,
            d AS feedback_date,
            YEAR(d)  AS feedback_year,
            MONTH(d) AS feedback_month,
            DATEPART(QUARTER, d) AS feedback_quarter,
            FORMAT(d, 'yyyy-MM') AS feedback_year_month,
            rating,
            TRIM(category) AS category_clean,
            CASE WHEN rating >= 4 THEN 'Positive'
                 WHEN rating = 3  THEN 'Neutral'
                 WHEN rating <= 2 THEN 'Negative'
                 ELSE 'Unknown' END AS sentiment,
            CASE WHEN rating = 5 THEN 'Excellent'
                 WHEN rating = 4 THEN 'Good'
                 WHEN rating = 3 THEN 'Average'
                 WHEN rating = 2 THEN 'Poor'
                 WHEN rating = 1 THEN 'Very Poor'
                 ELSE 'Invalid' END AS rating_label,
            CASE WHEN rating < 1 OR rating > 5 THEN 'Invalid rating'
                 WHEN category IS NULL OR category = '' THEN 'Missing category'
                 WHEN d > GETDATE() THEN 'Future date'
                 WHEN d < '2015-01-01' THEN 'Suspicious old date'
                 ELSE 'Valid' END AS quality_flag
        FROM base
    )
    SELECT
        CAST(feedback_id AS NVARCHAR(50)) AS feedback_key,
        CAST(feedback_id AS NVARCHAR(50)) AS feedback_id,
        CAST(customer_id_clean AS NVARCHAR(50)) AS customer_id,
        feedback_date, feedback_year, feedback_month, feedback_quarter,
        CAST(feedback_year_month AS VARCHAR(7)) AS feedback_year_month,
        rating,
        CAST(rating_label AS VARCHAR(20)) AS rating_label,
        CAST(sentiment AS VARCHAR(20)) AS sentiment,
        CAST(category_clean AS NVARCHAR(100)) AS category,
        CASE WHEN feedback_date > GETDATE() THEN 1 ELSE 0 END AS is_future_dated,
        CAST(quality_flag AS VARCHAR(50)) AS quality_flag,
        GETDATE() AS etl_load_date,
        CAST('bronze.feedback_raw' AS NVARCHAR(100)) AS etl_source

    FROM cleaned
    WHERE rating BETWEEN 1 AND 5;
