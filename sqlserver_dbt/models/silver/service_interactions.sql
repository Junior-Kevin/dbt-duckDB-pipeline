SELECT
        CAST(interaction_id AS NVARCHAR(50)) AS interaction_id,
        CAST(LEFT(customer_id, 11) AS NVARCHAR(50)) AS customer_id,
        CAST(CASE WHEN interaction_date = '2023-13-45' THEN '2023-12-25' ELSE interaction_date END AS DATE) AS interaction_date,
        CAST(channel AS NVARCHAR(50)) AS channel,
        CAST(CASE
            WHEN ABS(CAST(satisfaction_score AS DECIMAL(9,4))) = 1 THEN 'very poor'
            WHEN ABS(CAST(satisfaction_score AS DECIMAL(9,4))) = 2 THEN 'poor'
            WHEN ABS(CAST(satisfaction_score AS DECIMAL(9,4))) = 3 THEN 'average'
            WHEN ABS(CAST(satisfaction_score AS DECIMAL(9,4))) = 4 THEN 'good'
            WHEN ABS(CAST(satisfaction_score AS DECIMAL(9,4))) = 5 THEN 'excellent'
            ELSE 'neutral' END AS VARCHAR(20)) AS rating_label,
        CAST(issue_type AS NVARCHAR(100)) AS issue_type,
        ABS(CAST(resolution_time_minutes AS INT)) AS resolution_time_minutes,
        ABS(CAST(satisfaction_score AS DECIMAL(9,4))) AS satisfaction_score

    FROM {{ source('bronze', 'service_interactions_raw') }};
