-- Team 02 validation tests: every query must return failed_rows = 0

SELECT 'dim_key_unique_not_null' AS test_name, COUNT(*) - COUNT(DISTINCT program_key) AS failed_rows FROM t02_dev.dim_program;

SELECT 'dim_grain_unique' AS test_name, COUNT(*) AS failed_rows FROM (SELECT uni_code, program_id FROM t02_dev.dim_program GROUP BY uni_code, program_id HAVING COUNT(*) > 1) AS x;

SELECT 'fact_grain_unique' AS test_name, COUNT(*) AS failed_rows FROM (SELECT program_key, year FROM t02_dev.fact_program_offering GROUP BY program_key, year HAVING COUNT(*) > 1) AS x;

SELECT 'fact_no_orphans' AS test_name, COUNT(*) AS failed_rows FROM t02_dev.fact_program_offering AS f LEFT JOIN t02_dev.dim_program AS d ON f.program_key = d.program_key WHERE d.program_key IS NULL;

SELECT 'measures_valid' AS test_name, COUNT(*) AS failed_rows FROM t02_dev.fact_program_offering WHERE seats IS NULL OR enrolled_count IS NULL OR courses_offered IS NULL OR seats <= 0 OR enrolled_count < 0 OR enrolled_count > seats OR courses_offered < 0;

SELECT 'uni_code_in_source' AS test_name, COUNT(*) AS failed_rows
FROM t02_dev.dim_program d
WHERE NOT EXISTS (
    SELECT 1
    FROM t02_stg.stg_programs s
    WHERE UPPER(TRIM(s.uni_code)) = UPPER(TRIM(d.uni_code))
);

SELECT 'fact_matches_source' AS test_name, ABS((SELECT COUNT(*) FROM t02_stg.stg_university_programs) - (SELECT COUNT(*) FROM t02_dev.fact_program_offering)) + ABS((SELECT SUM(CAST(enrolled_count AS INT64)) FROM t02_stg.stg_university_programs) - (SELECT SUM(enrolled_count) FROM t02_dev.fact_program_offering)) AS failed_rows;
