WITH current_employee_version AS (
            SELECT
                hr.*,
                ROW_NUMBER() OVER (
                    PARTITION BY hr.employee_id
                    ORDER BY hr.valid_from DESC, hr.hire_date DESC, hr.full_name
                ) AS version_rank
            FROM {{ ref('hr') }} hr
        )
        SELECT
            CONVERT(INT, ROW_NUMBER() OVER (ORDER BY ce.employee_id)) AS employee_sk,
            ce.employee_id,
            eb.employee_key,
            ce.full_name,
            ce.display_name,
            ce.generated_email AS email,
            ce.gender,
            ce.job_title,
            ce.store_id,
            ce.valid_from,
            ce.birth_date,
            ce.age,
            ce.age_band,
            ce.generation,
            ce.hire_date,
            ce.salary,
            ce.salary_band,
            ce.salary_equity_flag,
            ce.education_level,
            ce.tenure_days,
            ce.tenure_months,
            ce.tenure_years,
            ce.tenure_band,
            ce.retention_risk,
            ce.employment_status,
            ce.contract_length_months,
            ce.contract_type,
            ce.department,
            ce.department_category,
            ce.job_level,
            ce.is_manager,
            ce.hire_season,
            ce.years_since_hire,
            ce.hire_cohort

        FROM current_employee_version ce
        LEFT JOIN {{ ref('dim_employee_bridge') }} eb ON ce.employee_id = eb.employee_id
        WHERE ce.version_rank = 1;
