-- 04_TEST.SQL
-- Run after staging, cleaning, and model loading.

-- 1. Row counts at each pipeline layer.
SELECT 'staging_faculty' AS table_name, COUNT(*) AS total_rows
FROM hec_staging.stg_faculty
UNION ALL
SELECT 'clean_faculty', COUNT(*)
FROM hec_clean.clean_faculty
UNION ALL
SELECT 'dim_faculty', COUNT(*)
FROM hec_dw.dim_faculty
UNION ALL
SELECT 'staging_faculty_year', COUNT(*)
FROM hec_staging.stg_faculty_year
UNION ALL
SELECT 'clean_faculty_year', COUNT(*)
FROM hec_clean.clean_faculty_year
UNION ALL
SELECT 'fact_faculty_year', COUNT(*)
FROM hec_dw.fact_faculty_year;

-- 2. Duplicate natural keys in the dimension.
SELECT faculty_id, COUNT(*) AS duplicate_count
FROM hec_dw.dim_faculty
GROUP BY faculty_id
HAVING COUNT(*) > 1;

-- 3. Duplicate fact business keys.
SELECT faculty_year_id, COUNT(*) AS duplicate_count
FROM hec_dw.fact_faculty_year
GROUP BY faculty_year_id
HAVING COUNT(*) > 1;

-- 4. Null checks for required dimension and fact columns.
SELECT
    COUNT(*) FILTER (WHERE faculty_id IS NULL) AS null_faculty_ids,
    COUNT(*) FILTER (WHERE faculty_key IS NULL) AS null_surrogate_keys
FROM hec_dw.dim_faculty;

SELECT
    COUNT(*) FILTER (WHERE faculty_year_id IS NULL) AS null_fact_ids,
    COUNT(*) FILTER (WHERE faculty_key IS NULL) AS null_faculty_keys,
    COUNT(*) FILTER (WHERE year IS NULL) AS null_years
FROM hec_dw.fact_faculty_year;

-- 5. Orphan fact rows: this should return zero rows.
SELECT f.*
FROM hec_dw.fact_faculty_year AS f
LEFT JOIN hec_dw.dim_faculty AS d
    ON d.faculty_key = f.faculty_key
WHERE d.faculty_key IS NULL;

-- 6. Confirm the foreign key exists.
SELECT
    tc.constraint_name,
    tc.table_schema,
    tc.table_name,
    kcu.column_name,
    ccu.table_schema AS referenced_table_schema,
    ccu.table_name AS referenced_table_name,
    ccu.column_name AS referenced_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
   AND tc.constraint_schema = kcu.constraint_schema
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
   AND ccu.constraint_schema = tc.constraint_schema
WHERE tc.constraint_type = 'FOREIGN KEY'
  AND tc.table_schema = 'hec_dw'
  AND tc.table_name = 'fact_faculty_year';

-- 7. Faculty-wise fact summary.
SELECT
    d.faculty_id,
    d.name,
    COUNT(f.faculty_year_id) AS yearly_records,
    SUM(f.salary_pkr) AS total_salary_pkr,
    SUM(f.courses_taught) AS total_courses_taught,
    MAX(f.years_experience) AS max_years_experience
FROM hec_dw.dim_faculty AS d
LEFT JOIN hec_dw.fact_faculty_year AS f
    ON f.faculty_key = d.faculty_key
GROUP BY d.faculty_key, d.faculty_id, d.name
ORDER BY d.faculty_id;

