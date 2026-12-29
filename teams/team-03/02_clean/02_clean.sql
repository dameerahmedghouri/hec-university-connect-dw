-- 02_CLEAN.SQL
-- Standardize and validate data before loading the dimensional model.

CREATE SCHEMA IF NOT EXISTS hec_clean;

CREATE TABLE IF NOT EXISTS hec_clean.clean_faculty (
    faculty_id       VARCHAR(50),
    name             TEXT,
    gender           TEXT,
    highest_degree   TEXT,
    designation      TEXT,
    department       TEXT,
    joining_date     DATE,
    current_salary   NUMERIC(12,2)
);

CREATE TABLE IF NOT EXISTS hec_clean.clean_faculty_year (
    faculty_year_id  VARCHAR(20),
    faculty_id       VARCHAR(50),
    year             INTEGER,
    salary_pkr       NUMERIC(12,2),
    courses_taught   INTEGER,
    years_experience INTEGER
);

TRUNCATE TABLE hec_clean.clean_faculty;

-- DISTINCT ON keeps one row per faculty_id.
-- Rows with invalid dates or salaries are excluded rather than causing a cast error.
INSERT INTO hec_clean.clean_faculty (
    faculty_id, name, gender, highest_degree, designation,
    department, joining_date, current_salary
)
SELECT DISTINCT ON (BTRIM(f.faculty_id))
    BTRIM(f.faculty_id),
    INITCAP(NULLIF(BTRIM(f.name), '')),
    INITCAP(NULLIF(BTRIM(f.gender), '')),
    INITCAP(NULLIF(BTRIM(f.highest_degree), '')),
    NULLIF(BTRIM(f.designation), ''),
    NULLIF(BTRIM(f.department), ''),
    CASE
        WHEN NULLIF(BTRIM(f.joining_date), '') ~ '^\d{4}-\d{2}-\d{2}$'
        THEN BTRIM(f.joining_date)::DATE
        ELSE NULL
    END,
    CASE
        WHEN NULLIF(REGEXP_REPLACE(BTRIM(f.current_salary), '[^0-9.]', '', 'g'), '') ~ '^\d+(\.\d+)?$'
        THEN REGEXP_REPLACE(BTRIM(f.current_salary), '[^0-9.]', '', 'g')::NUMERIC(12,2)
        ELSE NULL
    END
FROM hec_staging.stg_faculty AS f
WHERE NULLIF(BTRIM(f.faculty_id), '') IS NOT NULL
  AND LOWER(BTRIM(f.faculty_id)) <> 'faculty_id'
ORDER BY BTRIM(f.faculty_id), BTRIM(f.name);

TRUNCATE TABLE hec_clean.clean_faculty_year;

-- Keep one record per faculty_year_id and reject rows missing essential identifiers.
INSERT INTO hec_clean.clean_faculty_year (
    faculty_year_id, faculty_id, year, salary_pkr,
    courses_taught, years_experience
)
SELECT DISTINCT ON (BTRIM(fy.faculty_year_id))
    BTRIM(fy.faculty_year_id),
    BTRIM(fy.faculty_id),
    fy.year,
    fy.salary_pkr,
    fy.courses_taught,
    fy.year_experience
FROM hec_staging.faculty_year AS fy
WHERE NULLIF(BTRIM(fy.faculty_year_id), '') IS NOT NULL
  AND NULLIF(BTRIM(fy.faculty_id), '') IS NOT NULL
  AND fy.year IS NOT NULL
ORDER BY BTRIM(fy.faculty_year_id);

-- Cleaning summary.
SELECT 'clean_faculty' AS table_name, COUNT(*) AS total_rows
FROM hec_clean.clean_faculty
UNION ALL
SELECT 'clean_faculty_year', COUNT(*)
FROM hec_clean.clean_faculty_year;
