-- Team 10: Alumni & Employment — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T10_dim_employer_count' AS test, ABS(count(*) - 11) AS bad_rows FROM dw.dim_employer
UNION ALL
SELECT 'T10_fact_alumni_count', ABS(count(*) - 1200) FROM dw.fact_alumni_placement
UNION ALL
SELECT 'T10_valid_emp_status', count(*) FROM dw.fact_alumni_placement WHERE employment_status NOT IN ('Employed', 'Unemployed')
UNION ALL
SELECT 'T10_orphan_alumni_keys', count(*) FROM dw.fact_alumni_placement f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_employer e ON e.employer_key = f.employer_key LEFT JOIN dw.dim_date d ON d.date_key = f.job_start_date_key WHERE s.student_key IS NULL OR e.employer_key IS NULL OR d.date_key IS NULL;

