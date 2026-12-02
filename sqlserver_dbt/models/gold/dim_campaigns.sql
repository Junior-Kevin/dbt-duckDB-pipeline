SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY campaign_id)) AS campaign_key,
            campaign_id, campaign_name, campaign_type, channel

        FROM {{ ref('campaigns') }};
