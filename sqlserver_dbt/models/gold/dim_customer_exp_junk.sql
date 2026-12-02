WITH experience_rows AS (
    SELECT channel, rating_label, issue_type FROM {{ ref('service_interactions') }}
            UNION
            SELECT CONVERT(NVARCHAR(100), N'phone'), rating_label, category FROM {{ ref('feedback') }}
        ),
        unique_experience_rows AS (
            SELECT DISTINCT channel, rating_label, issue_type FROM experience_rows
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY channel, rating_label, issue_type)) AS cst_exp_junk_key,
            channel, rating_label, issue_type

        FROM unique_experience_rows;
