-- Team 03: Faculty Directory — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- 3. Team 03: fact_faculty_year (Grain: 1 row per faculty x year)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_faculty_year (
    faculty_year_key  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faculty_year_id   VARCHAR(25)   NOT NULL UNIQUE,
    faculty_key       INT           NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    university_key    INT           NOT NULL REFERENCES dw.dim_university(university_key),
    academic_year     SMALLINT      NOT NULL,
    salary_pkr        NUMERIC(12,2) NOT NULL CHECK (salary_pkr >= 0),
    courses_taught    SMALLINT      NOT NULL CHECK (courses_taught >= 0),
    years_experience  SMALLINT      NOT NULL CHECK (years_experience >= 0),
    CONSTRAINT uq_faculty_year UNIQUE (faculty_key, academic_year)
);

INSERT INTO dw.fact_faculty_year (
    faculty_year_id, faculty_key, university_key, academic_year,
    salary_pkr, courses_taught, years_experience
)
SELECT
    fy.faculty_year_id,
    f.faculty_key,
    u.university_key,
    fy.year,
    fy.salary_pkr,
    fy.courses_taught,
    fy.years_experience
FROM clean.faculty_yearly fy
JOIN dw.dim_faculty f    ON f.faculty_id = fy.faculty_id
JOIN dw.dim_university u ON u.uni_code = fy.uni_code;

CREATE INDEX ix_fact_fy_uni ON dw.fact_faculty_year(university_key);
CREATE INDEX ix_fact_fy_fac ON dw.fact_faculty_year(faculty_key);

-- -----------------------------------------------------------------------------
