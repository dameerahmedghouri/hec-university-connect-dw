-- Team 06: Tuition Fees — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 06: Fee Types (6 types)
CREATE TABLE dw.dim_fee_type (
    fee_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fee_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    fee_type_name  VARCHAR(100) NOT NULL,
    fee_category   VARCHAR(50)  NOT NULL,
    is_refundable  BOOLEAN      NOT NULL
);

INSERT INTO dw.dim_fee_type (fee_type_id, fee_type_name, fee_category, is_refundable)
SELECT fee_type_id, fee_type_name, fee_category, is_refundable
FROM clean.fee_types
ORDER BY fee_type_id;


-- 6. Team 06: fact_fee_payment (Grain: 1 row per fee challan)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_fee_payment (
    fee_payment_key   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    challan_no        VARCHAR(25)   NOT NULL UNIQUE,
    payment_id        VARCHAR(25),
    student_key       INT           NOT NULL REFERENCES dw.dim_student(student_key),
    university_key    INT           NOT NULL REFERENCES dw.dim_university(university_key),
    fee_type_key      SMALLINT      NOT NULL REFERENCES dw.dim_fee_type(fee_type_key),
    due_date_key      INT           NOT NULL REFERENCES dw.dim_date(date_key),
    payment_date_key  INT           NOT NULL REFERENCES dw.dim_date(date_key),
    semester_code     VARCHAR(20)   NOT NULL,
    bank_name         VARCHAR(60)   NOT NULL,
    is_paid           BOOLEAN       NOT NULL,
    amount_due_pkr    NUMERIC(12,2) NOT NULL CHECK (amount_due_pkr >= 0),
    amount_paid_pkr   NUMERIC(12,2) NOT NULL CHECK (amount_paid_pkr >= 0),
    outstanding_pkr   NUMERIC(12,2) NOT NULL CHECK (outstanding_pkr >= 0)
);

INSERT INTO dw.fact_fee_payment (
    challan_no, payment_id, student_key, university_key, fee_type_key,
    due_date_key, payment_date_key, semester_code, bank_name, is_paid,
    amount_due_pkr, amount_paid_pkr, outstanding_pkr
)
SELECT
    fc.challan_no,
    bp.payment_id,
    s.student_key,
    u.university_key,
    ft.fee_type_key,
    clean.to_date_key(fc.due_date),
    clean.to_date_key(bp.payment_date),
    fc.semester_code,
    COALESCE(bp.bank_name, 'Unpaid'),
    (bp.payment_id IS NOT NULL),
    fc.amount_due_pkr,
    COALESCE(bp.amount_paid_pkr, 0),
    GREATEST(fc.amount_due_pkr - COALESCE(bp.amount_paid_pkr, 0), 0)
FROM clean.fee_challans fc
LEFT JOIN clean.bank_payments bp ON bp.challan_no = fc.challan_no
JOIN dw.dim_student s            ON s.student_id = fc.student_id
JOIN dw.dim_university u         ON u.uni_code = fc.uni_code
JOIN dw.dim_fee_type ft          ON ft.fee_type_id = fc.fee_type_id;

CREATE INDEX ix_fact_fee_stu ON dw.fact_fee_payment(student_key);
CREATE INDEX ix_fact_fee_uni ON dw.fact_fee_payment(university_key);
CREATE INDEX ix_fact_fee_ft  ON dw.fact_fee_payment(fee_type_key);

-- -----------------------------------------------------------------------------

-- Team 06 fee collection summary view
CREATE VIEW dw.v_fee_collection_summary AS
SELECT
    u.uni_code,
    u.university_name,
    ft.fee_type_name,
    ft.fee_category,
    f.semester_code,
    COUNT(*)                                                                  AS total_challans,
    COUNT(*) FILTER (WHERE f.is_paid)                                         AS paid_challans,
    SUM(f.amount_due_pkr)                                                     AS total_billed_pkr,
    SUM(f.amount_paid_pkr)                                                    AS total_collected_pkr,
    SUM(f.outstanding_pkr)                                                    AS total_outstanding_pkr,
    ROUND(100.0 * SUM(f.amount_paid_pkr) / NULLIF(SUM(f.amount_due_pkr), 0), 2) AS collection_rate_pct
FROM dw.fact_fee_payment f
JOIN dw.dim_university u ON u.university_key = f.university_key
JOIN dw.dim_fee_type ft  ON ft.fee_type_key = f.fee_type_key
GROUP BY u.uni_code, u.university_name, ft.fee_type_name, ft.fee_category, f.semester_code;

