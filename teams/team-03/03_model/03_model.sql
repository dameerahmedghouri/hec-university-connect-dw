-- 03_MODEL.SQL
-- Star-schema model: one faculty dimension and one faculty-year fact table.
-- The fact table stores the surrogate faculty_key and references dim_faculty.

CREATE SCHEMA IF NOT EXISTS hec_dw;

CREATE TABLE IF NOT EXISTS hec_dw.dim_faculty (
    faculty_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faculty_id       VARCHAR(50) NOT NULL UNIQUE,
    name             TEXT,
    gender           TEXT,
    highest_degree   TEXT,
    designation      TEXT,
    department       TEXT,
    joining_date     DATE,
    current_salary   NUMERIC(12,2)
);

-- Load/update the dimension first so every fact can find its faculty_key.
INSERT INTO hec_dw.dim_faculty (
    faculty_id, name, gender, highest_degree, designation,
    department, joining_date, current_salary
)
SELECT
    faculty_id, name, gender, highest_degree, designation,
    department, joining_date, current_salary
FROM hec_clean.clean_faculty
ON CONFLICT (faculty_id) DO UPDATE
SET name           = EXCLUDED.name,
    gender         = EXCLUDED.gender,
    highest_degree = EXCLUDED.highest_degree,
    designation    = EXCLUDED.designation,
    department     = EXCLUDED.department,
    joining_date   = EXCLUDED.joining_date,
    current_salary = EXCLUDED.current_salary;

CREATE TABLE IF NOT EXISTS hec_dw.fact_faculty_year (
    faculty_year_id  VARCHAR(20) PRIMARY KEY,
    faculty_key      BIGINT NOT NULL,
    year             INTEGER NOT NULL,
    salary_pkr       NUMERIC(12,2),
    courses_taught   INTEGER,
    years_experience INTEGER,
    CONSTRAINT fk_fact_faculty
        FOREIGN KEY (faculty_key)
        REFERENCES hec_dw.dim_faculty (faculty_key)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- Add the FK safely if this table existed before the constraint was added.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.table_constraints
        WHERE constraint_schema = 'hec_dw'
          AND table_name = 'fact_faculty_year'
          AND constraint_name = 'fk_fact_faculty'
          AND constraint_type = 'FOREIGN KEY'
    ) THEN
        ALTER TABLE hec_dw.fact_faculty_year
        ADD CONSTRAINT fk_fact_faculty
        FOREIGN KEY (faculty_key)
        REFERENCES hec_dw.dim_faculty (faculty_key)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;
    END IF;
END $$;

-- Load the fact only after the dimension has been loaded.
-- Joining on faculty_id converts the natural key into the dimension's surrogate key.
INSERT INTO hec_dw.fact_faculty_year (
    faculty_year_id, faculty_key, year,
    salary_pkr, courses_taught, years_experience
)
SELECT
    fy.faculty_year_id,
    d.faculty_key,
    fy.year,
    fy.salary_pkr,
    fy.courses_taught,
    fy.years_experience
FROM hec_clean.clean_faculty_year AS fy
INNER JOIN hec_dw.dim_faculty AS d
    ON d.faculty_id = fy.faculty_id
ON CONFLICT (faculty_year_id) DO UPDATE
SET faculty_key      = EXCLUDED.faculty_key,
    year             = EXCLUDED.year,
    salary_pkr       = EXCLUDED.salary_pkr,
    courses_taught   = EXCLUDED.courses_taught,
    years_experience = EXCLUDED.years_experience;

-- Rows in clean fact data without a matching faculty dimension row are not loaded.
SELECT fy.*
FROM hec_clean.clean_faculty_year AS fy
LEFT JOIN hec_dw.dim_faculty AS d
    ON d.faculty_id = fy.faculty_id
WHERE d.faculty_key IS NULL;
