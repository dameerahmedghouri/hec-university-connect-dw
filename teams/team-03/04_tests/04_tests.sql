-- Team 03: Faculty Directory — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T03_dim_faculty_count' AS test, ABS(count(*) - 150) AS bad_rows FROM dw.dim_faculty
UNION ALL
SELECT 'T03_fact_faculty_year_count', ABS(count(*) - 450) FROM dw.fact_faculty_year
UNION ALL
SELECT 'T03_faculty_id_format', count(*) FROM dw.dim_faculty f JOIN dw.dim_university u ON u.university_key = f.university_key WHERE f.faculty_id !~ '^[A-Z]+-F-[0-9]{4}$' OR split_part(f.faculty_id, '-', 1) <> u.uni_code
UNION ALL
SELECT 'T03_faculty_year_unique', count(*) FROM (SELECT 1 FROM dw.fact_faculty_year GROUP BY faculty_key, academic_year HAVING count(*) > 1) x
UNION ALL
SELECT 'T03_orphan_faculty_keys', count(*) FROM dw.fact_faculty_year f LEFT JOIN dw.dim_faculty fa ON fa.faculty_key = f.faculty_key LEFT JOIN dw.dim_university u ON u.university_key = f.university_key WHERE fa.faculty_key IS NULL OR u.university_key IS NULL;

