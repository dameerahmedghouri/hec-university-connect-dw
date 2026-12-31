-- Team 07: Scholarships — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 07: Scholarships (8 schemes)
CREATE TABLE dw.dim_scholarship (
    scholarship_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scholarship_id    VARCHAR(10)   NOT NULL UNIQUE,
    scholarship_name  VARCHAR(150)  NOT NULL,
    scholarship_type  VARCHAR(30)   NOT NULL,
    funder            VARCHAR(80)   NOT NULL,
    max_amount_pkr    NUMERIC(12,2) NOT NULL CHECK (max_amount_pkr > 0)
);

INSERT INTO dw.dim_scholarship (
    scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
)
SELECT scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
FROM clean.scholarship_programs
ORDER BY scholarship_id;


-- 7. Team 07: fact_scholarship_award (Grain: 1 row per scholarship award)
--    award_status stored as degenerate dimension (no extra dim_award_status).
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_scholarship_award (
    award_key            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    award_id             VARCHAR(25)   NOT NULL UNIQUE,
    student_key          INT           NOT NULL REFERENCES dw.dim_student(student_key),
    university_key       INT           NOT NULL REFERENCES dw.dim_university(university_key),
    scholarship_key      INT           NOT NULL REFERENCES dw.dim_scholarship(scholarship_key),
    award_date_key       INT           NOT NULL REFERENCES dw.dim_date(date_key),
    award_status         VARCHAR(20)   NOT NULL CHECK (award_status IN ('Approved', 'Pending', 'Rejected')),
    is_final_decision    BOOLEAN       NOT NULL,
    amount_awarded_pkr   NUMERIC(12,2) NOT NULL CHECK (amount_awarded_pkr >= 0),
    exceeds_program_max  BOOLEAN       NOT NULL
);

INSERT INTO dw.fact_scholarship_award (
    award_id, student_key, university_key, scholarship_key,
    award_date_key, award_status, is_final_decision, amount_awarded_pkr, exceeds_program_max
)
SELECT
    sa.award_id,
    s.student_key,
    u.university_key,
    sp.scholarship_key,
    clean.to_date_key(sa.award_date),
    sa.status_name,
    (sa.status_name IN ('Approved', 'Rejected')),
    sa.amount_awarded_pkr,
    (sa.amount_awarded_pkr > sp.max_amount_pkr)
FROM clean.scholarship_awards sa
JOIN dw.dim_student s      ON s.student_id = sa.student_id
JOIN dw.dim_university u   ON u.uni_code = sa.uni_code
JOIN dw.dim_scholarship sp ON sp.scholarship_id = sa.scholarship_id;

CREATE INDEX ix_fact_sch_stu ON dw.fact_scholarship_award(student_key);
CREATE INDEX ix_fact_sch_uni ON dw.fact_scholarship_award(university_key);
CREATE INDEX ix_fact_sch_prg ON dw.fact_scholarship_award(scholarship_key);
CREATE INDEX ix_fact_sch_dt  ON dw.fact_scholarship_award(award_date_key);

-- -----------------------------------------------------------------------------
