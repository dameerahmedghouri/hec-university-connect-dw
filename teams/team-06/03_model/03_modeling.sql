-- 03_MODELING.SQL
-- Simple star schema: dimensions + fee challan fact table.

CREATE SCHEMA IF NOT EXISTS fee_dw;

DROP TABLE IF EXISTS fee_dw.fact_fee_challan CASCADE;
DROP TABLE IF EXISTS fee_dw.dim_student CASCADE;
DROP TABLE IF EXISTS fee_dw.dim_semester CASCADE;
DROP TABLE IF EXISTS fee_dw.dim_fee_type CASCADE;

CREATE TABLE fee_dw.dim_fee_type (
    fee_type_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fee_type_id TEXT NOT NULL UNIQUE,
    fee_type_name TEXT NOT NULL,
    fee_category TEXT NOT NULL,
    is_refundable_flag SMALLINT NOT NULL CHECK (is_refundable_flag IN (0,1))
);

INSERT INTO fee_dw.dim_fee_type
(fee_type_id, fee_type_name, fee_category, is_refundable_flag)
SELECT fee_type_id, fee_type_name, fee_category, is_refundable_flag
FROM fee_dw.clean_fee_types
ON CONFLICT (fee_type_id) DO UPDATE SET
 fee_type_name=EXCLUDED.fee_type_name,
 fee_category=EXCLUDED.fee_category,
 is_refundable_flag=EXCLUDED.is_refundable_flag;

CREATE TABLE fee_dw.dim_student (
    student_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id TEXT NOT NULL UNIQUE
);

INSERT INTO fee_dw.dim_student(student_id)
SELECT DISTINCT student_id
FROM fee_dw.clean_fee_challans
ON CONFLICT (student_id) DO NOTHING;

CREATE TABLE fee_dw.dim_semester (
    semester_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    semester_name TEXT NOT NULL UNIQUE
);

INSERT INTO fee_dw.dim_semester(semester_name)
SELECT DISTINCT semester
FROM fee_dw.clean_fee_challans
ON CONFLICT (semester_name) DO NOTHING;

CREATE TABLE fee_dw.fact_fee_challan (
    challan_no TEXT PRIMARY KEY,
    student_key BIGINT NOT NULL REFERENCES fee_dw.dim_student(student_key),
    fee_type_key BIGINT NOT NULL REFERENCES fee_dw.dim_fee_type(fee_type_key),
    semester_key BIGINT NOT NULL REFERENCES fee_dw.dim_semester(semester_key),
    amount_due NUMERIC(12,2) NOT NULL CHECK (amount_due > 0),
    due_date DATE NOT NULL,
    source_file TEXT,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO fee_dw.fact_fee_challan
(challan_no, student_key, fee_type_key, semester_key, amount_due, due_date, source_file)
SELECT c.challan_no, s.student_key, f.fee_type_key, sem.semester_key,
       c.amount_due, c.due_date, c.source_file
FROM fee_dw.clean_fee_challans c
JOIN fee_dw.dim_student s ON s.student_id=c.student_id
JOIN fee_dw.dim_fee_type f ON f.fee_type_id=c.fee_type_id
JOIN fee_dw.dim_semester sem ON sem.semester_name=c.semester
ON CONFLICT (challan_no) DO UPDATE SET
 student_key=EXCLUDED.student_key,
 fee_type_key=EXCLUDED.fee_type_key,
 semester_key=EXCLUDED.semester_key,
 amount_due=EXCLUDED.amount_due,
 due_date=EXCLUDED.due_date,
 source_file=EXCLUDED.source_file,
 loaded_at=CURRENT_TIMESTAMP;

-- Useful reporting query
SELECT ft.fee_category, sem.semester_name,
       COUNT(*) AS total_challans,
       SUM(f.amount_due) AS total_amount
FROM fee_dw.fact_fee_challan f
JOIN fee_dw.dim_fee_type ft USING (fee_type_key)
JOIN fee_dw.dim_semester sem USING (semester_key)
GROUP BY ft.fee_category, sem.semester_name
ORDER BY sem.semester_name, ft.fee_category;
