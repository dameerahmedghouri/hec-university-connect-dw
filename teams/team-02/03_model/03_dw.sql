-- Team 02: Academic Programs — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- 2. Team 02: fact_program_offering (Grain: 1 row per university x program x year)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_program_offering (
    offering_key     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    university_key   INT      NOT NULL REFERENCES dw.dim_university(university_key),
    program_key      INT      NOT NULL REFERENCES dw.dim_program(program_key),
    academic_year    SMALLINT NOT NULL,
    seats            INT      NOT NULL CHECK (seats >= 0),
    enrolled_count   INT      NOT NULL CHECK (enrolled_count >= 0),
    courses_offered  INT      NOT NULL CHECK (courses_offered >= 0),
    CONSTRAINT uq_program_offering UNIQUE (university_key, program_key, academic_year)
);

INSERT INTO dw.fact_program_offering (
    university_key, program_key, academic_year, seats, enrolled_count, courses_offered
)
SELECT
    u.university_key,
    p.program_key,
    up.year,
    up.seats,
    up.enrolled_count,
    up.courses_offered
FROM clean.university_programs up
JOIN dw.dim_university u ON u.uni_code = up.uni_code
JOIN dw.dim_program p    ON p.program_code = up.program_code;

CREATE INDEX ix_fact_po_uni  ON dw.fact_program_offering(university_key);
CREATE INDEX ix_fact_po_prog ON dw.fact_program_offering(program_key);

-- -----------------------------------------------------------------------------
