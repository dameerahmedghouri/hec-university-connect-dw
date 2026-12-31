-- Team 02: Academic Programs — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T02_dim_program_key_unique' AS test,
       count(*) - count(DISTINCT program_code) AS bad_rows FROM dw.dim_program
UNION ALL
SELECT 'T02_no_bscs_alias', count(*) FROM dw.dim_program WHERE program_code = 'BS-CS'
UNION ALL
SELECT 'T02_fact_offering_source_match',
       ABS((SELECT count(*) FROM dw.fact_program_offering)
           - (SELECT count(*) FROM clean.university_programs))
UNION ALL
SELECT 'T02_offering_grain_unique', count(*) FROM (SELECT 1 FROM dw.fact_program_offering GROUP BY university_key, program_key, academic_year HAVING count(*) > 1) x
UNION ALL
SELECT 'T02_orphan_program_keys', count(*) FROM dw.fact_program_offering f LEFT JOIN dw.dim_program p ON p.program_key = f.program_key LEFT JOIN dw.dim_university u ON u.university_key = f.university_key WHERE p.program_key IS NULL OR u.university_key IS NULL;

