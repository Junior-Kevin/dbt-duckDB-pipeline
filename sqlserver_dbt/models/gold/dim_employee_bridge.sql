{{ config(
    post_hook=[
        "CREATE UNIQUE NONCLUSTERED INDEX [UX_dim_employee_bridge_employee_id] ON {{ this }} ([employee_id])"
    ]
) }}

SELECT CONVERT(INT, ROW_NUMBER() OVER (ORDER BY employee_id)) AS employee_key, employee_id

        FROM (SELECT DISTINCT employee_id FROM {{ ref('hr') }} WHERE employee_id IS NOT NULL) e;
