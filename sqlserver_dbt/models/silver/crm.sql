WITH deduplicated AS (
        -- Keep one row per customer, preferring rows with a churn_date,
        -- then the most recent registration.
        SELECT
            customer_id, valid_from, first_name, last_name, gender, birth_date, phone, email,
            county, town, customer_segment, acquisition_channel,
            registration_date, churn_date, loyalty_tier,
            communication_preferences, feedback_score,
            ROW_NUMBER() OVER (
                PARTITION BY customer_id
                ORDER BY valid_from DESC,
                         CASE WHEN churn_date IS NULL THEN 1 ELSE 2 END,
                         registration_date DESC
            ) AS row_num
        FROM {{ source('bronze', 'crm_raw') }}
        WHERE customer_id NOT LIKE '%DUP%'
          AND customer_id IS NOT NULL
    ),
    cleaned AS (
        SELECT
            customer_id,
            -- Title-case first and last names
            TRIM(UPPER(LEFT(LOWER(first_name), 1)) + LOWER(SUBSTRING(first_name, 2, LEN(first_name)))) AS first_name,
            TRIM(UPPER(LEFT(LOWER(last_name), 1))  + LOWER(SUBSTRING(last_name, 2, LEN(last_name))))   AS last_name,
            CASE
                WHEN TRIM(LOWER(gender)) IN ('male', 'm') THEN 'Male'
                WHEN TRIM(LOWER(gender)) IN ('female', 'f') THEN 'Female'
                WHEN TRIM(LOWER(gender)) = 'other' THEN 'Other'
                ELSE 'Not Specified'
            END AS gender,
            birth_date        AS raw_birth_date,
            registration_date AS raw_registration_date,
            churn_date        AS raw_churn_date,
            -- Strip spaces, dashes, and leading +
            TRIM(REPLACE(REPLACE(REPLACE(phone, ' ', ''), '-', ''), '+', '')) AS phone,
            -- Replace placeholder 'example' domain with gmail
            TRIM(LOWER(REPLACE(email, 'example', 'gmail'))) AS email,
            TRIM(UPPER(LEFT(county, 1)) + LOWER(SUBSTRING(county, 2, LEN(county)))) AS county,
            TRIM(UPPER(LEFT(town, 1))   + LOWER(SUBSTRING(town, 2, LEN(town))))     AS town,
            COALESCE(NULLIF(TRIM(customer_segment), ''), 'Unknown') AS customer_segment,
            COALESCE(NULLIF(TRIM(acquisition_channel), ''), 'Unknown') AS acquisition_channel,
            CASE WHEN loyalty_tier IN ('Platinum','Gold','Silver','Bronze') THEN loyalty_tier ELSE 'Bronze' END AS loyalty_tier,
            COALESCE(communication_preferences, 'Email') AS communication_preferences,
            TRY_CAST(feedback_score AS DECIMAL(5,2)) AS feedback_score,
            -- Deterministic offset from customer_id: same input -> same output
            ABS(CHECKSUM(customer_id))
                % (DATEDIFF(DAY, CONVERT(DATE, '1978-01-01', 23), CONVERT(DATE, '2010-12-31', 23)) + 1) AS random_days
        FROM deduplicated
        WHERE row_num = 1
    ),
    date_converted AS (
        SELECT
            *,
            -- Accept the date only if it is a valid non-sentinel value
            CASE
                WHEN ISDATE(raw_birth_date) = 1
                 AND raw_birth_date NOT LIKE '%[^0-9-]%'
                 AND raw_birth_date NOT IN ('2023-13-45', '1900-01-01')
                THEN CAST(raw_birth_date AS DATE)
                ELSE DATEADD(DAY, random_days, CONVERT(DATE, '1978-01-01', 23))
            END AS clean_birth_date,
            CASE
                WHEN ISDATE(raw_registration_date) = 1
                 AND raw_registration_date NOT LIKE '%[^0-9-]%'
                 AND raw_registration_date NOT IN ('2023-13-45', '1900-01-01')
                THEN CAST(raw_registration_date AS DATE)
                ELSE DATEADD(DAY, random_days, CONVERT(DATE, '1978-01-01', 23))
            END AS clean_registration_date,
            CASE
                WHEN raw_churn_date IS NULL THEN NULL
                WHEN ISDATE(raw_churn_date) = 1
                 AND raw_churn_date NOT LIKE '%[^0-9-]%'
                 AND raw_churn_date NOT IN ('2023-13-45', '1900-01-01')
                THEN CAST(raw_churn_date AS DATE)
                ELSE DATEADD(DAY, random_days, CONVERT(DATE, '1978-01-01', 23))
            END AS clean_churn_date
        FROM cleaned
    ),
    customer_primary_store AS (
        -- For each customer, find the store they shopped at most,
        -- and that store's county as their home county.
        SELECT
            c.customer_id,
            p.store_id AS primary_store_id,
            s.county   AS home_county,
            ROW_NUMBER() OVER (
                PARTITION BY c.customer_id
                ORDER BY COUNT(*) DESC, p.store_id
            ) AS rn
        FROM date_converted c
        INNER JOIN {{ source('bronze', 'pos_transactions_raw') }} p ON c.customer_id = p.customer_id
        INNER JOIN {{ source('bronze', 'stores_raw') }} s           ON p.store_id    = s.store_id
        GROUP BY c.customer_id, p.store_id, s.county
    ),
    final_data AS (
        SELECT
            dc.customer_id, dc.first_name, dc.last_name,
            CONCAT(dc.first_name, ' ', dc.last_name) AS full_name,
            dc.gender,
            dc.clean_birth_date AS birth_date,
            age_metrics.completed_age AS age,
            CASE
                WHEN dc.clean_birth_date IS NULL THEN 'Unknown'
                WHEN age_metrics.completed_age < 18 THEN 'Under 18'
                WHEN age_metrics.completed_age BETWEEN 18 AND 24 THEN '18-24'
                WHEN age_metrics.completed_age BETWEEN 25 AND 34 THEN '25-34'
                WHEN age_metrics.completed_age BETWEEN 35 AND 49 THEN '35-49'
                WHEN age_metrics.completed_age BETWEEN 50 AND 64 THEN '50-64'
                ELSE '65+'
            END AS age_band,
            -- Generation derived from birth year
            CASE
                WHEN dc.clean_birth_date IS NULL THEN 'Unknown'
                WHEN YEAR(dc.clean_birth_date) BETWEEN 2013 AND YEAR(GETDATE()) THEN 'Gen Alpha'
                WHEN YEAR(dc.clean_birth_date) BETWEEN 1997 AND 2012 THEN 'Gen Z'
                WHEN YEAR(dc.clean_birth_date) BETWEEN 1981 AND 1996 THEN 'Millennial'
                WHEN YEAR(dc.clean_birth_date) BETWEEN 1965 AND 1980 THEN 'Gen X'
                WHEN YEAR(dc.clean_birth_date) BETWEEN 1945 AND 1964 THEN 'Boomer'
                ELSE 'Other/Unknown'
            END AS generation,
            -- Normalize Kenyan phone numbers to local format
            CASE
                WHEN LEN(dc.phone) = 9  AND dc.phone LIKE '7%'    THEN CONCAT('07', dc.phone)
                WHEN LEN(dc.phone) = 9  AND dc.phone LIKE '1%'    THEN CONCAT('01', dc.phone)
                WHEN LEN(dc.phone) = 10 AND dc.phone LIKE '07%'   THEN dc.phone
                WHEN LEN(dc.phone) = 12 AND dc.phone LIKE '2547%' THEN CONCAT('0', RIGHT(dc.phone, 9))
                ELSE dc.phone
            END AS phone,
            dc.email, dc.county, dc.town,
            dc.customer_segment, dc.acquisition_channel,
            dc.clean_registration_date AS registration_date,
            dc.clean_churn_date        AS churn_date,
            dc.loyalty_tier, dc.communication_preferences, dc.feedback_score,
            COALESCE(cps.home_county, 'Unknown') AS home_county,
            cps.primary_store_id,
            CASE WHEN dc.clean_churn_date IS NOT NULL AND dc.clean_churn_date <= GETDATE() THEN 1 ELSE 0 END AS is_churned,
            DATEDIFF(DAY,   dc.clean_registration_date, ISNULL(dc.clean_churn_date, GETDATE())) AS tenure_days,
            tenure_metrics.completed_tenure_months AS tenure_months,
            CASE
                WHEN DATEDIFF(DAY, dc.clean_registration_date, ISNULL(dc.clean_churn_date, GETDATE())) < 30  THEN 'New (<30 days)'
                WHEN DATEDIFF(DAY, dc.clean_registration_date, ISNULL(dc.clean_churn_date, GETDATE())) < 90  THEN 'Recent (30-90 days)'
                WHEN DATEDIFF(DAY, dc.clean_registration_date, ISNULL(dc.clean_churn_date, GETDATE())) < 180 THEN 'Regular (3-6 months)'
                WHEN DATEDIFF(DAY, dc.clean_registration_date, ISNULL(dc.clean_churn_date, GETDATE())) < 365 THEN 'Established (6-12 months)'
                ELSE 'Loyal (>1 year)'
            END AS tenure_band,
            YEAR(dc.clean_registration_date)              AS registration_year,
            MONTH(dc.clean_registration_date)             AS registration_month,
            DATEPART(QUARTER, dc.clean_registration_date) AS registration_quarter,
            CASE WHEN dc.email IS NOT NULL AND CHARINDEX('@', dc.email) > 0
                 THEN RIGHT(dc.email, LEN(dc.email) - CHARINDEX('@', dc.email)) END AS email_domain,
            LEFT(dc.phone, 3) AS phone_prefix,
            CASE WHEN LEN(dc.phone) BETWEEN 10 AND 12 AND dc.phone NOT LIKE '%[^0-9]%' THEN 1 ELSE 0 END AS is_phone_valid,
            CASE WHEN dc.email LIKE '%_@__%.__%' THEN 1 ELSE 0 END AS is_email_valid
        FROM date_converted dc
        LEFT JOIN customer_primary_store cps
               ON dc.customer_id = cps.customer_id AND cps.rn = 1
        CROSS APPLY (
            SELECT CASE
                WHEN dc.clean_birth_date IS NULL THEN NULL
                ELSE DATEDIFF(YEAR, dc.clean_birth_date, GETDATE())
                    - CASE
                        WHEN DATEADD(
                            YEAR,
                            DATEDIFF(YEAR, dc.clean_birth_date, GETDATE()),
                            dc.clean_birth_date
                        ) > CONVERT(DATE, GETDATE()) THEN 1
                        ELSE 0
                      END
            END AS completed_age
        ) AS age_metrics
        CROSS APPLY (
            SELECT DATEDIFF(
                    MONTH,
                    dc.clean_registration_date,
                    ISNULL(dc.clean_churn_date, GETDATE())
                )
                - CASE
                    WHEN DATEADD(
                        MONTH,
                        DATEDIFF(
                            MONTH,
                            dc.clean_registration_date,
                            ISNULL(dc.clean_churn_date, GETDATE())
                        ),
                        dc.clean_registration_date
                    ) > ISNULL(dc.clean_churn_date, GETDATE()) THEN 1
                    ELSE 0
                  END AS completed_tenure_months
        ) AS tenure_metrics
    )
    SELECT
        customer_id, first_name, last_name, full_name, gender, birth_date, age, age_band,
        generation,
        phone, email, county, town, customer_segment, acquisition_channel,
        registration_date, churn_date, loyalty_tier, communication_preferences, feedback_score,
        home_county, primary_store_id, is_churned, tenure_days, tenure_months, tenure_band,
        registration_year, registration_month, registration_quarter, email_domain,
        phone_prefix, is_phone_valid, is_email_valid
    FROM final_data
    WHERE customer_id IS NOT NULL;
