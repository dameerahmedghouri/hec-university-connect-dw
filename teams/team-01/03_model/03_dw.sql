-- Team 01: Students & Admissions — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- 1. Team 01: fact_admission (Grain: 1 row per applicant)
--    Stores applicant demographics directly because source APP-UNI-NNNNN IDs
--    have no cross-walk column to operational UNI-YY-NNNNN student_ids.
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_admission (
    admission_key       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    applicant_id        VARCHAR(25)  NOT NULL UNIQUE,
    full_name           VARCHAR(120) NOT NULL,
    gender              VARCHAR(15)  NOT NULL,
    dob_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    home_city           VARCHAR(60)  NOT NULL,
    home_province       VARCHAR(60)  NOT NULL,
    home_area_type      VARCHAR(20)  NOT NULL,
    university_key      INT          NOT NULL REFERENCES dw.dim_university(university_key),
    program_key         INT          NOT NULL REFERENCES dw.dim_program(program_key),
    admission_date_key  INT          NOT NULL REFERENCES dw.dim_date(date_key),
    admission_status    VARCHAR(20)  NOT NULL CHECK (admission_status IN ('Admitted', 'Rejected', 'Waiting')),
    is_admitted         BOOLEAN      NOT NULL,
    merit_no            INT,
    entry_test_marks    NUMERIC(5,2) NOT NULL CHECK (entry_test_marks BETWEEN 0 AND 100)
);

INSERT INTO dw.fact_admission (
    applicant_id, full_name, gender, dob_date_key,
    home_city, home_province, home_area_type,
    university_key, program_key, admission_date_key,
    admission_status, is_admitted, merit_no, entry_test_marks
)
SELECT
    a.applicant_id,
    a.full_name,
    a.gender,
    clean.to_date_key(a.dob),
    a.home_city,
    a.home_province,
    a.home_area_type,
    u.university_key,
    p.program_key,
    clean.to_date_key(a.admission_date),
    s.status,
    (s.status = 'Admitted'),
    s.merit_no,
    a.entry_test_marks
FROM clean.applicants a
JOIN clean.admission_status s  ON s.applicant_id = a.applicant_id
JOIN dw.dim_university u       ON u.uni_code = a.uni_code
JOIN dw.dim_program p          ON p.program_code = a.program_code;

CREATE INDEX ix_fact_adm_uni  ON dw.fact_admission(university_key);
CREATE INDEX ix_fact_adm_prog ON dw.fact_admission(program_key);
CREATE INDEX ix_fact_adm_date ON dw.fact_admission(admission_date_key);

-- -----------------------------------------------------------------------------
