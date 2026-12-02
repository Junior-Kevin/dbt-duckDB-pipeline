WITH DateCleaned AS (
        SELECT
            employee_id, first_name, last_name, gender, department, job_title,
            salary,
			CASE
	           WHEN store_id IS NULL THEN 'HQ' ELSE
		       SUBSTRING(store_id,1,9)
	        END store_id, shift_pattern,
            -- Convert date strings safely; sentinel value -> NULL
            TRY_CAST(CASE WHEN valid_from = '2023-13-45' OR valid_from LIKE '%[^0-9-]%' THEN NULL ELSE valid_from END AS DATE) AS valid_from,
            TRY_CAST(CASE WHEN valid_to   = '2023-13-45' OR valid_to   LIKE '%[^0-9-]%' THEN NULL ELSE valid_to   END AS DATE) AS valid_to,
            TRY_CAST(CASE WHEN birth_date = '2023-13-45' OR birth_date LIKE '%[^0-9-]%' THEN NULL ELSE birth_date END AS DATE) AS birth_date,
            TRY_CAST(CASE WHEN hire_date  = '2023-13-45' OR hire_date  LIKE '%[^0-9-]%' THEN NULL ELSE hire_date  END AS DATE) AS hire_date,
            TRY_CAST(salary AS INT) AS salary_clean
        FROM {{ source('bronze', 'hr_raw') }}
        WHERE employee_id NOT LIKE '%DUP'
    ),
    EducationData AS (
        SELECT
            *,
            -- Education is not in the source; inferred deterministically
            -- from the employee_id so re-runs are reproducible.
            CASE
                WHEN job_title IN ('Store Manager','Finance Manager','Warehouse Manager','Supply Chain Manager','IT Manager','HR Manager')
                    THEN CASE ABS(CHECKSUM(employee_id)) % 3
                            WHEN 0 THEN 'Bachelor''s Degree' WHEN 1 THEN 'Master''s Degree' ELSE 'MBA' END
                WHEN job_title IN ('Marketing Manager','Brand Officer','Recruiter','Accountant','Senior Sales',
                                   'Procurement Officer','Logistics Officer','Customer Care','Digital Officer',
                                   'Auditor','Systems Admin','HR Officer')
                    THEN 'Bachelor''s Degree'
                WHEN job_title IN ('Supervisor','Assistant Manager')
                    THEN CASE ABS(CHECKSUM(employee_id)) % 3
                            WHEN 0 THEN 'Bachelor''s Degree' WHEN 1 THEN 'Master''s Degree' ELSE 'Associate Degree' END
                WHEN job_title IN ('Cashier','Sales Associate','Stock Keeper','Loader','Forklift Operator',
                                   'Security','Support','Promoter')
                    THEN CASE ABS(CHECKSUM(employee_id)) % 3
                            WHEN 0 THEN 'High School Diploma' WHEN 1 THEN 'Some College' ELSE 'Associate Degree' END
                WHEN job_title IS NULL
                    THEN CASE ABS(CHECKSUM(employee_id)) % 5
                            WHEN 0 THEN 'High School Diploma' WHEN 1 THEN 'Some College'
                            WHEN 2 THEN 'Associate Degree' WHEN 3 THEN 'Bachelor''s Degree'
                            ELSE 'Master''s Degree' END
                ELSE CASE ABS(CHECKSUM(employee_id)) % 4
                        WHEN 0 THEN 'High School Diploma' WHEN 1 THEN 'Some College'
                        WHEN 2 THEN 'Associate Degree' ELSE 'Bachelor''s Degree' END
            END AS education_level
        FROM DateCleaned
    )
    SELECT
        CAST(employee_id AS NVARCHAR(50)) AS employee_id,
        CAST(first_name  AS NVARCHAR(100)) AS first_name,
        CAST(last_name   AS NVARCHAR(100)) AS last_name,
        CAST(gender      AS VARCHAR(20)) AS gender,
        CAST(department  AS NVARCHAR(100)) AS department,
        -- Fill in a job title based on department when missing
        CAST(CASE
            WHEN job_title IS NULL AND department = 'Finance'          THEN 'Finance Analyst'
            WHEN job_title IS NULL AND department = 'HR'               THEN 'HR Officer'
            WHEN job_title IS NULL AND department = 'IT'               THEN 'Support'
            WHEN job_title IS NULL AND department = 'Marketing'        THEN 'Brand Officer'
            WHEN job_title IS NULL AND department = 'Sales'            THEN 'Promoter'
            WHEN job_title IS NULL AND department = 'Store Operations' THEN 'Cashier'
            WHEN job_title IS NULL AND department = 'Supply Chain'     THEN 'Procurement Officer'
            WHEN job_title IS NULL AND department = 'Warehouse'        THEN 'Stock Keeper'
            ELSE job_title END AS NVARCHAR(100)) AS job_title,
        CAST(store_id      AS NVARCHAR(50)) AS store_id,
        CAST(shift_pattern AS NVARCHAR(50)) AS shift_pattern,
        -- valid_from is backfilled from the previous row's valid_to + 1
        CAST(COALESCE(CAST(DATEADD(DAY, 1, LAG(valid_to) OVER (PARTITION BY employee_id ORDER BY valid_from, valid_to)) AS DATE), valid_from) AS DATE) AS valid_from,
        CAST(CASE WHEN valid_to IS NULL THEN GETDATE() ELSE valid_to END AS DATE) AS valid_to,
        birth_date, hire_date,
        COALESCE(salary_clean, 0) AS salary,
        CAST(education_level AS VARCHAR(50)) AS education_level,
        metrics.completed_age AS age,
        CASE
            WHEN birth_date IS NULL THEN 'Unknown'
            WHEN metrics.completed_age < 25 THEN 'Gen Z (18-24)'
            WHEN metrics.completed_age < 35 THEN 'Young Millennial (25-34)'
            WHEN metrics.completed_age < 45 THEN 'Senior Millennial (35-44)'
            WHEN metrics.completed_age < 55 THEN 'Gen X (45-54)'
            ELSE 'Boomer+ (55+)' END AS generation,
        CONCAT(COALESCE(first_name, ''), ' ', COALESCE(last_name, '')) AS full_name,
        LEFT(COALESCE(first_name, 'N'), 1) + '. ' + COALESCE(last_name, 'Unknown') AS display_name,
        LOWER(CONCAT(COALESCE(first_name, 'unknown'), '.', COALESCE(last_name, 'unknown'), '@company.com')) AS generated_email,
        CASE WHEN hire_date IS NOT NULL THEN DATEDIFF(DAY,   hire_date, GETDATE()) END AS tenure_days,
        metrics.completed_tenure_months AS tenure_months,
        metrics.completed_tenure_years AS tenure_years,
        CASE
            WHEN hire_date IS NULL THEN 'Unknown'
            WHEN metrics.completed_tenure_years < 1  THEN 'Probation (<1 year)'
            WHEN metrics.completed_tenure_years < 3  THEN 'Junior (1-3 years)'
            WHEN metrics.completed_tenure_years < 5  THEN 'Mid (3-5 years)'
            WHEN metrics.completed_tenure_years < 10 THEN 'Senior (5-10 years)'
            ELSE 'Veteran (10+ years)' END AS tenure_band,
        CASE
            WHEN hire_date IS NULL THEN 'Unknown'
            WHEN metrics.completed_tenure_years BETWEEN 1 AND 2 THEN 'High Risk'
            WHEN metrics.completed_tenure_years > 10 THEN 'Low Risk'
            ELSE 'Medium Risk' END AS retention_risk,
        CASE
            WHEN valid_to IS NULL THEN 'Active'
            WHEN valid_to >= CONVERT(DATE, GETDATE()) THEN 'Active'
            ELSE 'Inactive/Terminated' END AS employment_status,
        CASE WHEN valid_from IS NULL THEN NULL ELSE DATEDIFF(MONTH, valid_from, COALESCE(valid_to, GETDATE())) END AS contract_length_months,
        CASE
            WHEN valid_from IS NULL THEN 'Unknown'
            WHEN DATEDIFF(MONTH, valid_from, COALESCE(valid_to, GETDATE())) <= 12 THEN 'Short-term Contract'
            WHEN DATEDIFF(MONTH, valid_from, COALESCE(valid_to, GETDATE())) <= 24 THEN 'Medium-term Contract'
            WHEN valid_to IS NULL THEN 'Permanent'
            ELSE 'Long-term Contract' END AS contract_type,
        CASE
            WHEN salary_clean < 30000  THEN 'Entry Level (<30K)'
            WHEN salary_clean < 45000  THEN 'Junior (30-45K)'
            WHEN salary_clean < 60000  THEN 'Mid (45-60K)'
            WHEN salary_clean < 80000  THEN 'Senior (60-80K)'
            WHEN salary_clean < 100000 THEN 'Lead (80-100K)'
            ELSE 'Executive (100K+)' END AS salary_band,
        CASE
            WHEN hire_date IS NULL OR salary_clean IS NULL THEN 'Unknown'
            WHEN salary_clean < 30000 AND metrics.completed_tenure_years > 5 THEN 'Underpaid'
            WHEN salary_clean > 80000 AND metrics.completed_tenure_years < 2 THEN 'Overpaid'
            ELSE 'Market Rate' END AS salary_equity_flag,
        CASE
            WHEN department IN ('Sales','Marketing','Brand') THEN 'Revenue'
            WHEN department IN ('HR','Finance','IT','Legal') THEN 'Corporate'
            WHEN department IN ('Warehouse','Logistics','Operations') THEN 'Operations'
            WHEN department IN ('Customer Care','Support') THEN 'Customer Service'
            ELSE COALESCE(department, 'Other') END AS department_category,
        CASE
            WHEN job_title LIKE '%Manager%' OR job_title LIKE '%Director%' THEN 'Management'
            WHEN job_title LIKE '%Senior%' OR job_title LIKE '%Lead%' THEN 'Senior'
            WHEN job_title LIKE '%Assistant%' OR job_title LIKE '%Junior%' THEN 'Junior'
            WHEN job_title LIKE '%Intern%' THEN 'Intern'
            ELSE COALESCE(job_title, 'Staff') END AS job_level,
        CAST(CASE WHEN job_title LIKE '%Manager%' OR job_title LIKE '%Director%'
                    OR job_title LIKE '%Supervisor%' OR job_title LIKE '%Lead%'
                  THEN 1 ELSE 0 END AS BIT) AS is_manager,
        CASE WHEN hire_date IS NOT NULL THEN DATEPART(MONTH,   hire_date) END AS hire_month,
        CASE WHEN hire_date IS NOT NULL THEN DATEPART(QUARTER, hire_date) END AS hire_quarter,
        CASE
            WHEN hire_date IS NULL THEN 'Unknown'
            WHEN DATEPART(MONTH, hire_date) IN (12,1,2) THEN 'Winter'
            WHEN DATEPART(MONTH, hire_date) IN (3,4,5)  THEN 'Spring'
            WHEN DATEPART(MONTH, hire_date) IN (6,7,8)  THEN 'Summer'
            ELSE 'Fall' END AS hire_season,
        CASE WHEN hire_date IS NOT NULL THEN YEAR(hire_date) END AS hire_year,
        metrics.completed_tenure_years AS years_since_hire,
        CASE
            WHEN hire_date IS NULL THEN 'Unknown'
            ELSE CONCAT(YEAR(hire_date), '-',
                CASE WHEN DATEPART(MONTH, hire_date) <= 3 THEN 'Q1'
                     WHEN DATEPART(MONTH, hire_date) <= 6 THEN 'Q2'
                     WHEN DATEPART(MONTH, hire_date) <= 9 THEN 'Q3'
                     ELSE 'Q4' END) END AS hire_cohort,
        CASE
            WHEN gender IN ('Male','M') THEN 'Male'
            WHEN gender IN ('Female','F') THEN 'Female'
            ELSE 'Other/Not Specified' END AS gender_category,
        CASE
            WHEN birth_date IS NULL THEN 'Unknown'
            WHEN metrics.completed_age < 30 THEN 'Under 30'
            WHEN metrics.completed_age < 40 THEN '30-39'
            WHEN metrics.completed_age < 50 THEN '40-49'
            ELSE '50+' END AS age_band

    FROM EducationData
    CROSS APPLY (
        SELECT
            CASE
                WHEN birth_date IS NULL THEN NULL
                ELSE DATEDIFF(YEAR, birth_date, GETDATE())
                    - CASE
                        WHEN DATEADD(YEAR, DATEDIFF(YEAR, birth_date, GETDATE()), birth_date)
                            > CONVERT(DATE, GETDATE()) THEN 1
                        ELSE 0
                      END
            END AS completed_age,
            CASE
                WHEN hire_date IS NULL THEN NULL
                ELSE DATEDIFF(YEAR, hire_date, GETDATE())
                    - CASE
                        WHEN DATEADD(YEAR, DATEDIFF(YEAR, hire_date, GETDATE()), hire_date)
                            > CONVERT(DATE, GETDATE()) THEN 1
                        ELSE 0
                      END
            END AS completed_tenure_years,
            CASE
                WHEN hire_date IS NULL THEN NULL
                ELSE DATEDIFF(MONTH, hire_date, GETDATE())
                    - CASE
                        WHEN DATEADD(MONTH, DATEDIFF(MONTH, hire_date, GETDATE()), hire_date)
                            > GETDATE() THEN 1
                        ELSE 0
                      END
            END AS completed_tenure_months
    ) AS metrics;
