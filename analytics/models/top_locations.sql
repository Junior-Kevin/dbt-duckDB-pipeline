SELECT 
 job_location AS location,
    COUNT(*) AS postings
  FROM {{ ref('job_postings') }}
GROUP BY job_location
ORDER BY COUNT(*) DESC
LIMIT 10