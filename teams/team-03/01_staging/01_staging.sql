-- 01_STAGING.SQL
-- Raw landing tables. Load the source CSV/data into these tables first.
CREATE SCHEMA IF NOT EXISTS hec_staging;

CREATE TABLE IF NOT EXISTS hec_staging.stg_faculty (
    faculty_id       TEXT,
    name             TEXT,
    gender           TEXT,
    highest_degree   TEXT,
    designation      TEXT,
    department       TEXT,
    joining_date     TEXT,
    current_salary   TEXT
);

CREATE TABLE IF NOT EXISTS hec_staging.stg_faculty_year (
    faculty_year_id  VARCHAR(20),
    faculty_id       VARCHAR(20),
    year             INTEGER,
    salary_pkr       NUMERIC(12,2),
    courses_taught   INTEGER,
    year_experience  INTEGER,
    uni_code         VARCHAR(10),
    date_key         INTEGER
);

-- Check the number of rows loaded into each staging table.
SELECT 'stg_faculty' AS table_name, COUNT(*) AS total_rows
FROM hec_staging.stg_faculty
UNION ALL
SELECT 'faculty_year', COUNT(*)
FROM hec_staging.faculty_year;
