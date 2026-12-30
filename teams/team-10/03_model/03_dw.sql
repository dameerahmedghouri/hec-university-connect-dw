-- Team 10: Alumni & Employment — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 10: Employers (11 employers incl. E000 Not Employed)
CREATE TABLE dw.dim_employer (
    employer_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id    VARCHAR(10)  NOT NULL UNIQUE,
    employer_name  VARCHAR(150) NOT NULL,
    industry       VARCHAR(80)  NOT NULL,
    city           VARCHAR(60)  NOT NULL,
    employer_size  VARCHAR(30)  NOT NULL
);

INSERT INTO dw.dim_employer (employer_id, employer_name, industry, city, employer_size)
SELECT employer_id, employer_name, industry, city, employer_size
FROM clean.employers
ORDER BY employer_id;

-- =============================================================================

-- 10. Team 10: fact_alumni_placement (Grain: 1 row per graduate survey response)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_alumni_placement (
    placement_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    placement_id       VARCHAR(25)   NOT NULL UNIQUE,
    student_key        INT           NOT NULL UNIQUE REFERENCES dw.dim_student(student_key),
    university_key     INT           NOT NULL REFERENCES dw.dim_university(university_key),
    employer_key       INT           NOT NULL REFERENCES dw.dim_employer(employer_key),
    job_start_date_key INT           NOT NULL REFERENCES dw.dim_date(date_key),
    graduation_year    SMALLINT      NOT NULL,
    final_cgpa         NUMERIC(4,2)  NOT NULL CHECK (final_cgpa BETWEEN 0 AND 4),
    employment_status  VARCHAR(20)   NOT NULL CHECK (employment_status IN ('Employed', 'Unemployed')),
    is_employed        BOOLEAN       NOT NULL,
    start_salary_pkr   NUMERIC(12,2) NOT NULL CHECK (start_salary_pkr >= 0),
    months_to_job      SMALLINT      NOT NULL CHECK (months_to_job >= 0)
);

INSERT INTO dw.fact_alumni_placement (
    placement_id, student_key, university_key, employer_key, job_start_date_key,
    graduation_year, final_cgpa, employment_status, is_employed,
    start_salary_pkr, months_to_job
)
SELECT
    es.placement_id,
    s.student_key,
    u.university_key,
    e.employer_key,
    clean.to_date_key(es.job_start_date),
    g.graduation_year,
    g.final_cgpa,
    es.employment_status,
    (es.employment_status = 'Employed'),
    es.start_salary_pkr,
    es.months_to_job
FROM clean.employment_survey es
JOIN clean.graduates g   ON g.student_id = es.student_id
JOIN dw.dim_student s    ON s.student_id = es.student_id
JOIN dw.dim_university u ON u.uni_code = es.uni_code
JOIN dw.dim_employer e   ON e.employer_id = es.employer_id;

CREATE INDEX ix_fact_alum_uni ON dw.fact_alumni_placement(university_key);
CREATE INDEX ix_fact_alum_emp ON dw.fact_alumni_placement(employer_key);

-- =============================================================================

-- Team 10 alumni employment summary view
CREATE VIEW dw.v_alumni_employment_summary AS
SELECT
    u.uni_code,
    u.university_name,
    f.graduation_year,
    COUNT(*)                                                                  AS total_graduates,
    COUNT(*) FILTER (WHERE f.is_employed)                                     AS employed_graduates,
    ROUND(100.0 * COUNT(*) FILTER (WHERE f.is_employed) / NULLIF(COUNT(*), 0), 2) AS employment_rate_pct,
    ROUND(AVG(f.final_cgpa), 2)                                               AS avg_cgpa,
    ROUND(AVG(f.start_salary_pkr) FILTER (WHERE f.is_employed), 2)            AS avg_start_salary_pkr,
    ROUND(AVG(f.months_to_job) FILTER (WHERE f.is_employed), 2)               AS avg_months_to_job
FROM dw.fact_alumni_placement f
JOIN dw.dim_university u ON u.university_key = f.university_key
GROUP BY u.uni_code, u.university_name, f.graduation_year;

-- Cross-domain HEC executive scorecard view
CREATE VIEW dw.v_university_executive_summary AS
SELECT
