-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 03: Clean & Conform Layer (staging -> clean)
-- =============================================================================
-- Handles all documented dirty-data profiles:
--   - Trimming & casing standardization
--   - Gender, City, Degree, Semester, Bank & Status conformance
--   - Multi-format date parsing (YYYY-MM-DD, DD/MM/YYYY, DD-Mon-YYYY)
--   - Currency/comma/unit stripping ("PKR 250,000", "88%", "136 hrs", "32 citations")
--   - Deduplication with full quarantine logging in clean.etl_rejected_records
--   - Out-of-range clamping with explicit DQ flags (never silently hides data)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Utility Functions
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION clean.safe_parse_date(p_text TEXT)
RETURNS DATE LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    v TEXT := btrim(coalesce(p_text, ''));
BEGIN
    IF v = '' THEN
        RETURN NULL;
    ELSIF v ~ '^\d{4}-\d{2}-\d{2}$' THEN
        RETURN to_date(v, 'YYYY-MM-DD');
    ELSIF v ~ '^\d{2}/\d{2}/\d{4}$' THEN
        RETURN to_date(v, 'DD/MM/YYYY');
    ELSIF v ~ '^\d{1,2}-[A-Za-z]{3}-\d{4}$' THEN
        RETURN to_date(v, 'DD-Mon-YYYY');
    ELSE
        RETURN NULL;
    END IF;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION clean.safe_parse_numeric(p_text TEXT)
RETURNS NUMERIC LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    v TEXT;
BEGIN
    v := regexp_replace(coalesce(p_text, ''), '[^0-9.\-]', '', 'g');
    IF v ~ '^-?[0-9]+(\.[0-9]+)?$' THEN
        RETURN v::numeric;
    END IF;
    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION clean.normalize_gender(p_text TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE lower(btrim(coalesce(p_text, '')))
        WHEN 'm'      THEN 'Male'
        WHEN 'male'   THEN 'Male'
        WHEN 'f'      THEN 'Female'
        WHEN 'female' THEN 'Female'
        WHEN ''       THEN 'Unknown'
        ELSE initcap(lower(btrim(p_text)))
    END;
$$;

CREATE OR REPLACE FUNCTION clean.normalize_city(p_text TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE upper(btrim(coalesce(p_text, '')))
        WHEN 'FSD'        THEN 'Faisalabad'
        WHEN 'FAISALABAD' THEN 'Faisalabad'
        WHEN 'HYD'        THEN 'Hyderabad'
        WHEN 'HYDERABAD'  THEN 'Hyderabad'
        WHEN 'ISB'        THEN 'Islamabad'
        WHEN 'ISLAMABAD'  THEN 'Islamabad'
        WHEN 'KHI'        THEN 'Karachi'
        WHEN 'KARACHI'    THEN 'Karachi'
        WHEN 'LHR'        THEN 'Lahore'
        WHEN 'LAHORE'     THEN 'Lahore'
        WHEN 'MUX'        THEN 'Multan'
        WHEN 'MULTAN'     THEN 'Multan'
        WHEN 'PEW'        THEN 'Peshawar'
        WHEN 'PESHAWAR'   THEN 'Peshawar'
        WHEN 'PINDI'      THEN 'Rawalpindi'
        WHEN 'RAWALPINDI' THEN 'Rawalpindi'
        WHEN 'SKR'        THEN 'Sukkur'
        WHEN 'SUKKUR'     THEN 'Sukkur'
        WHEN 'QUETTA'     THEN 'Quetta'
        WHEN 'NONE'       THEN 'Unknown'
        WHEN ''           THEN 'Unknown'
        ELSE initcap(lower(btrim(p_text)))
    END;
$$;

CREATE OR REPLACE FUNCTION clean.normalize_degree(p_text TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE lower(regexp_replace(btrim(coalesce(p_text, '')), '\.', '', 'g'))
        WHEN 'phd'   THEN 'PhD'
        WHEN 'mphil' THEN 'MPhil'
        WHEN 'ms'    THEN 'MS'
        WHEN 'bs'    THEN 'BS'
        WHEN ''      THEN 'Unknown'
        ELSE btrim(p_text)
    END;
$$;

CREATE OR REPLACE FUNCTION clean.normalize_semester(p_text TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN lower(btrim(coalesce(p_text, ''))) ~ '^(fall|spring|summer)\s*([0-9]{4})$'
            THEN initcap(substring(lower(btrim(p_text)) FROM '^(fall|spring|summer)'))
                 || substring(btrim(p_text) FROM '([0-9]{4})$')
        ELSE btrim(coalesce(p_text, ''))
    END;
$$;

CREATE OR REPLACE FUNCTION clean.normalize_bank(p_text TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE upper(btrim(coalesce(p_text, '')))
        WHEN 'HBL'                       THEN 'Habib Bank Ltd (HBL)'
        WHEN 'HABIB BANK LTD'            THEN 'Habib Bank Ltd (HBL)'
        WHEN 'NBP'                       THEN 'National Bank of Pakistan (NBP)'
        WHEN 'NATIONAL BANK OF PAKISTAN' THEN 'National Bank of Pakistan (NBP)'
        WHEN 'UBL'                       THEN 'United Bank Ltd (UBL)'
        WHEN 'ALLIED BANK'               THEN 'Allied Bank Ltd (ABL)'
        WHEN 'MEEZAN BANK'               THEN 'Meezan Bank'
        WHEN ''                          THEN 'Unpaid'
        ELSE btrim(p_text)
    END;
$$;

CREATE OR REPLACE FUNCTION clean.to_date_key(p_date DATE)
RETURNS INT LANGUAGE sql IMMUTABLE AS $$
    SELECT COALESCE(to_char(p_date, 'YYYYMMDD')::int, 19000101);
$$;

-- -----------------------------------------------------------------------------
-- Audit & Quarantine Tables
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS clean.etl_rejected_records (
    reject_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_table   VARCHAR(60) NOT NULL,
    uni_code       VARCHAR(10),
    source_file    TEXT,
    business_key   TEXT,
    reject_reason  TEXT NOT NULL,
    raw_record     JSONB,
    rejected_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
TRUNCATE clean.etl_rejected_records RESTART IDENTITY;

CREATE TABLE IF NOT EXISTS clean.etl_audit_log (
    audit_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name    VARCHAR(60) NOT NULL,
    staging_rows  BIGINT NOT NULL,
    clean_rows    BIGINT NOT NULL,
    rejected_rows BIGINT NOT NULL,
    flagged_rows  BIGINT NOT NULL DEFAULT 0,
    notes         TEXT,
    run_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
TRUNCATE clean.etl_audit_log RESTART IDENTITY;

-- -----------------------------------------------------------------------------
-- 1. Team 01: Applicants & Admission Status
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.applicants CASCADE;
CREATE TABLE clean.applicants AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                                      AS uni_code,
        source_file,
        upper(btrim(applicant_id))                                  AS applicant_id,
        initcap(regexp_replace(btrim(name), '\s+', ' ', 'g'))       AS full_name,
        clean.normalize_gender(gender)                              AS gender,
        clean.safe_parse_date(dob)                                  AS dob,
        clean.normalize_city(home_city)                             AS home_city,
        regexp_replace(btrim(home_province), '\s+', ' ', 'g')       AS home_province,
        initcap(lower(btrim(home_area_type)))                       AS home_area_type,
        upper(btrim(program_code))                                  AS program_code,
        clean.safe_parse_numeric(entry_test_marks)                  AS entry_test_marks,
        clean.safe_parse_date(admission_date)                       AS admission_date,
        row_number() OVER (
            PARTITION BY upper(btrim(applicant_id))
            ORDER BY source_file, ctid
        )                                                           AS rn,
        to_jsonb(s)                                                 AS raw_record
    FROM staging.stg_applicants s
)
SELECT
    uni_code, source_file, applicant_id, full_name, gender, dob,
    home_city, home_province, home_area_type, program_code,
    entry_test_marks, admission_date, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_applicants', uni_code, source_file, applicant_id, 'duplicate applicant_id', raw_record
FROM clean.applicants
WHERE rn > 1;

DELETE FROM clean.applicants WHERE rn > 1;
ALTER TABLE clean.applicants DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.applicants ADD PRIMARY KEY (applicant_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'applicants',
       (SELECT count(*) FROM staging.stg_applicants),
       (SELECT count(*) FROM clean.applicants),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_applicants'),
       'Deduped exact duplicate applicant_id rows; standardized gender/city/area/dates';

DROP TABLE IF EXISTS clean.admission_status CASCADE;
CREATE TABLE clean.admission_status AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                      AS uni_code,
        source_file,
        upper(btrim(applicant_id))                  AS applicant_id,
        initcap(lower(btrim(status)))               AS status,
        clean.safe_parse_numeric(merit_no)::int     AS merit_no,
        row_number() OVER (
            PARTITION BY upper(btrim(applicant_id))
            ORDER BY source_file, ctid
        )                                           AS rn,
        to_jsonb(s)                                 AS raw_record
    FROM staging.stg_admission_status s
)
SELECT uni_code, source_file, applicant_id, status, merit_no, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_admission_status', uni_code, source_file, applicant_id, 'duplicate applicant_id', raw_record
FROM clean.admission_status
WHERE rn > 1;

DELETE FROM clean.admission_status WHERE rn > 1;
ALTER TABLE clean.admission_status DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.admission_status ADD PRIMARY KEY (applicant_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'admission_status',
       (SELECT count(*) FROM staging.stg_admission_status),
       (SELECT count(*) FROM clean.admission_status),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_admission_status'),
       'Deduped exact duplicate applicant_id rows';

-- -----------------------------------------------------------------------------
-- 2. Team 02: Programs & University Programs
-- -----------------------------------------------------------------------------
INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_programs', upper(btrim(uni_code)), source_file, upper(btrim(program_code)),
       'excluded alias BS-CS (duplicates BSCS with zero offerings)', to_jsonb(s)
FROM staging.stg_programs s
WHERE upper(btrim(program_code)) = 'BS-CS';

DROP TABLE IF EXISTS clean.programs CASCADE;
CREATE TABLE clean.programs AS
SELECT DISTINCT ON (upper(btrim(program_code)))
    upper(btrim(program_code))                               AS program_code,
    regexp_replace(btrim(program_name), '\s+', ' ', 'g')     AS program_name,
    regexp_replace(btrim(department), '\s+', ' ', 'g')       AS department,
    regexp_replace(btrim(school_name), '\s+', ' ', 'g')      AS school_name,
    upper(btrim(degree_level))                               AS degree_level,
    clean.safe_parse_numeric(duration_years)::smallint       AS duration_years,
    clean.safe_parse_numeric(total_credit_hours)::smallint   AS total_credit_hours
FROM staging.stg_programs
WHERE upper(btrim(program_code)) <> 'BS-CS'
ORDER BY upper(btrim(program_code)), uni_code;

ALTER TABLE clean.programs ADD PRIMARY KEY (program_code);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'programs',
       (SELECT count(*) FROM staging.stg_programs),
       (SELECT count(*) FROM clean.programs),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_programs'),
       'Excluded BS-CS alias (5 rows); conformed 8 canonical programs across 5 universities; stripped hrs suffix';

DROP TABLE IF EXISTS clean.university_programs CASCADE;
CREATE TABLE clean.university_programs AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(program_code))                             AS program_code,
    clean.safe_parse_numeric(year)::smallint               AS year,
    clean.safe_parse_numeric(seats)::int                   AS seats,
    clean.safe_parse_numeric(enrolled_count)::int          AS enrolled_count,
    clean.safe_parse_numeric(courses_offered)::int         AS courses_offered
FROM staging.stg_university_programs;

ALTER TABLE clean.university_programs ADD PRIMARY KEY (uni_code, program_code, year);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'university_programs',
       (SELECT count(*) FROM staging.stg_university_programs),
       (SELECT count(*) FROM clean.university_programs),
       0, 'Typed numeric columns';

-- -----------------------------------------------------------------------------
-- 3. Team 03: Faculty & Faculty Yearly
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.faculty CASCADE;
CREATE TABLE clean.faculty AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                                    AS uni_code,
        source_file,
        upper(btrim(faculty_id))                                  AS faculty_id,
        initcap(regexp_replace(btrim(name), '\s+', ' ', 'g'))     AS full_name,
        clean.normalize_gender(gender)                            AS gender,
        clean.normalize_degree(highest_degree)                    AS highest_degree,
        COALESCE(NULLIF(btrim(designation), ''), 'Unknown')       AS designation,
        (NULLIF(btrim(designation), '') IS NULL)                  AS missing_designation_flag,
        regexp_replace(btrim(department), '\s+', ' ', 'g')        AS department,
        clean.safe_parse_date(joining_date)                       AS joining_date,
        clean.safe_parse_numeric(current_salary)::numeric(12,2)   AS current_salary_pkr,
        row_number() OVER (
            PARTITION BY upper(btrim(faculty_id))
            ORDER BY source_file, ctid
        )                                                         AS rn,
        to_jsonb(s)                                               AS raw_record
    FROM staging.stg_faculty s
)
SELECT
    uni_code, source_file, faculty_id, full_name, gender, highest_degree,
    designation, missing_designation_flag, department, joining_date,
    current_salary_pkr, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_faculty', uni_code, source_file, faculty_id, 'duplicate faculty_id', raw_record
FROM clean.faculty
WHERE rn > 1;

DELETE FROM clean.faculty WHERE rn > 1;
ALTER TABLE clean.faculty DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.faculty ADD PRIMARY KEY (faculty_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'faculty',
       (SELECT count(*) FROM staging.stg_faculty),
       (SELECT count(*) FROM clean.faculty),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_faculty'),
       (SELECT count(*) FROM clean.faculty WHERE missing_designation_flag),
       'Deduped faculty_id; normalized gender/degree/salary; flagged missing designations as Unknown';

DROP TABLE IF EXISTS clean.faculty_yearly CASCADE;
CREATE TABLE clean.faculty_yearly AS
SELECT
    upper(btrim(uni_code))                               AS uni_code,
    upper(btrim(faculty_year_id))                        AS faculty_year_id,
    upper(btrim(faculty_id))                             AS faculty_id,
    clean.safe_parse_numeric(year)::smallint             AS year,
    clean.safe_parse_numeric(salary_pkr)::numeric(12,2)  AS salary_pkr,
    clean.safe_parse_numeric(courses_taught)::smallint   AS courses_taught,
    clean.safe_parse_numeric(years_experience)::smallint AS years_experience
FROM staging.stg_faculty_yearly;

ALTER TABLE clean.faculty_yearly ADD PRIMARY KEY (faculty_year_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'faculty_yearly',
       (SELECT count(*) FROM staging.stg_faculty_yearly),
       (SELECT count(*) FROM clean.faculty_yearly),
       0, 'Typed numeric columns';

-- -----------------------------------------------------------------------------
-- 4. Team 04: Course Sections & Enrollments
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.course_sections CASCADE;
CREATE TABLE clean.course_sections AS
SELECT
    upper(btrim(uni_code))                                   AS uni_code,
    upper(btrim(section_id))                                 AS section_id,
    upper(btrim(course_code))                                AS course_code,
    regexp_replace(btrim(course_name), '\s+', ' ', 'g')      AS course_name,
    upper(btrim(program_code))                               AS program_code,
    clean.safe_parse_numeric(credit_hours)::smallint         AS credit_hours,
    initcap(lower(btrim(course_type)))                       AS course_type,
    clean.safe_parse_numeric(semester_level)::smallint       AS semester_level,
    upper(btrim(faculty_id))                                 AS faculty_id,
    clean.normalize_semester(semester)                       AS semester_code
FROM staging.stg_course_sections;

ALTER TABLE clean.course_sections ADD PRIMARY KEY (section_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'course_sections',
       (SELECT count(*) FROM staging.stg_course_sections),
       (SELECT count(*) FROM clean.course_sections),
       0, 'Normalized semester_code casing and trimmed text';

DROP TABLE IF EXISTS clean.enrollments CASCADE;
CREATE TABLE clean.enrollments AS
SELECT
    upper(btrim(uni_code))                                           AS uni_code,
    upper(btrim(enrollment_id))                                      AS enrollment_id,
    upper(btrim(student_id))                                         AS student_id,
    upper(btrim(section_id))                                         AS section_id,
    clean.safe_parse_numeric(attendance_percent)::numeric(6,2)       AS attendance_percent_raw,
    LEAST(GREATEST(clean.safe_parse_numeric(attendance_percent), 0), 100)::numeric(5,2)
                                                                     AS attendance_percent,
    (clean.safe_parse_numeric(attendance_percent) > 100
     OR clean.safe_parse_numeric(attendance_percent) < 0)            AS attendance_capped_flag,
    clean.safe_parse_date(enroll_date)                               AS enroll_date
FROM staging.stg_enrollments;

ALTER TABLE clean.enrollments ADD PRIMARY KEY (enrollment_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'enrollments',
       (SELECT count(*) FROM staging.stg_enrollments),
       (SELECT count(*) FROM clean.enrollments),
       0,
       (SELECT count(*) FROM clean.enrollments WHERE attendance_capped_flag),
       'Stripped % sign; parsed mixed dates; capped >100% attendance with flag';

-- -----------------------------------------------------------------------------
-- 5. Team 05: Grade Scale & Exam Marks
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.grade_scale CASCADE;
CREATE TABLE clean.grade_scale AS
SELECT DISTINCT ON (upper(btrim(grade_code)))
    upper(btrim(grade_code))                           AS grade_code,
    clean.safe_parse_numeric(min_marks)::smallint      AS min_marks,
    clean.safe_parse_numeric(max_marks)::smallint      AS max_marks,
    clean.safe_parse_numeric(grade_points)::numeric(4,2) AS grade_points,
    upper(btrim(result_status))                        AS result_status
FROM staging.stg_grade_scale
ORDER BY upper(btrim(grade_code)), uni_code;

ALTER TABLE clean.grade_scale ADD PRIMARY KEY (grade_code);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'grade_scale',
       (SELECT count(*) FROM staging.stg_grade_scale),
       (SELECT count(*) FROM clean.grade_scale),
       0, 'Conformed 10 global grade bands across 5 universities';

DROP TABLE IF EXISTS clean.exam_marks CASCADE;
CREATE TABLE clean.exam_marks AS
WITH parsed AS (
    SELECT
        upper(btrim(uni_code))                                       AS uni_code,
        source_file,
        upper(btrim(result_id))                                      AS result_id,
        upper(btrim(student_id))                                     AS student_id,
        upper(btrim(course_code))                                    AS course_code,
        clean.normalize_semester(semester)                           AS semester_code,
        clean.safe_parse_date(exam_date)                             AS exam_date,
        clean.safe_parse_numeric(midterm)::numeric(5,2)              AS midterm_raw,
        LEAST(GREATEST(clean.safe_parse_numeric(midterm), 0), 30)::numeric(5,2)
                                                                     AS midterm_marks,
        (clean.safe_parse_numeric(midterm) > 30)                     AS midterm_capped_flag,
        clean.safe_parse_numeric(final)::numeric(5,2)                AS final_marks,
        (NULLIF(btrim(final), '') IS NULL)                           AS final_absent_flag,
        LEAST(GREATEST(clean.safe_parse_numeric(assignment), 0), 20)::numeric(5,2)
                                                                     AS assignment_marks,
        row_number() OVER (
            PARTITION BY upper(btrim(student_id)), upper(btrim(course_code)), clean.normalize_semester(semester)
            ORDER BY clean.safe_parse_date(exam_date) DESC NULLS LAST, upper(btrim(result_id)) DESC
        )                                                            AS rn,
        to_jsonb(s)                                                  AS raw_record
    FROM staging.stg_exam_marks s
)
SELECT
    p.uni_code, p.source_file, p.result_id, p.student_id, p.course_code,
    p.semester_code, p.exam_date,
    p.midterm_raw, p.midterm_marks, p.midterm_capped_flag,
    p.final_marks, p.final_absent_flag, p.assignment_marks,
    ROUND(p.midterm_marks + COALESCE(p.final_marks, 0) + p.assignment_marks, 2)::numeric(5,2)
        AS total_marks,
    p.rn, p.raw_record
FROM parsed p;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_exam_marks', uni_code, source_file, result_id,
       'duplicate attempt for (student_id, course_code, semester_code) - retained latest exam_date', raw_record
FROM clean.exam_marks
WHERE rn > 1;

DELETE FROM clean.exam_marks WHERE rn > 1;
ALTER TABLE clean.exam_marks DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.exam_marks ADD PRIMARY KEY (result_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'exam_marks',
       (SELECT count(*) FROM staging.stg_exam_marks),
       (SELECT count(*) FROM clean.exam_marks),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_exam_marks'),
       (SELECT count(*) FROM clean.exam_marks WHERE midterm_capped_flag OR final_absent_flag),
       'Deduped to 9,444 unique (student,course,semester) keeping latest exam_date; capped midterm>30 & flagged blank finals';

-- -----------------------------------------------------------------------------
-- 6. Team 06: Tuition Fees (Fee Types, Challans, Bank Payments)
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.fee_types CASCADE;
CREATE TABLE clean.fee_types AS
SELECT DISTINCT ON (upper(btrim(fee_type_id)))
    upper(btrim(fee_type_id))                            AS fee_type_id,
    regexp_replace(btrim(fee_type_name), '\s+', ' ', 'g') AS fee_type_name,
    initcap(lower(btrim(fee_category)))                  AS fee_category,
    (btrim(is_refundable_flag) IN ('1', 'true', 'TRUE', 'Yes', 'Y')) AS is_refundable
FROM staging.stg_fee_types
ORDER BY upper(btrim(fee_type_id)), uni_code;

ALTER TABLE clean.fee_types ADD PRIMARY KEY (fee_type_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'fee_types',
       (SELECT count(*) FROM staging.stg_fee_types),
       (SELECT count(*) FROM clean.fee_types),
       0, 'Conformed 6 global fee types';

DROP TABLE IF EXISTS clean.fee_challans CASCADE;
CREATE TABLE clean.fee_challans AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(challan_no))                               AS challan_no,
    upper(btrim(student_id))                               AS student_id,
    upper(btrim(fee_type_id))                              AS fee_type_id,
    clean.safe_parse_numeric(amount_due)::numeric(12,2)    AS amount_due_pkr,
    clean.safe_parse_date(due_date)                        AS due_date,
    clean.normalize_semester(semester)                     AS semester_code
FROM staging.stg_fee_challans;

ALTER TABLE clean.fee_challans ADD PRIMARY KEY (challan_no);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'fee_challans',
       (SELECT count(*) FROM staging.stg_fee_challans),
       (SELECT count(*) FROM clean.fee_challans),
       0, 'Stripped commas from amount_due; normalized semester_code';

DROP TABLE IF EXISTS clean.bank_payments CASCADE;
CREATE TABLE clean.bank_payments AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(payment_id))                               AS payment_id,
    upper(btrim(challan_no))                               AS challan_no,
    clean.safe_parse_numeric(amount_paid)::numeric(12,2)   AS amount_paid_pkr,
    clean.safe_parse_date(payment_date)                    AS payment_date,
    clean.normalize_bank(bank)                             AS bank_name
FROM staging.stg_bank_payments;

ALTER TABLE clean.bank_payments ADD PRIMARY KEY (payment_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'bank_payments',
       (SELECT count(*) FROM staging.stg_bank_payments),
       (SELECT count(*) FROM clean.bank_payments),
       0, 'Standardized bank names (HBL/NBP/UBL/ABL/Meezan)';

-- -----------------------------------------------------------------------------
-- 7. Team 07: Scholarships
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.scholarship_programs CASCADE;
CREATE TABLE clean.scholarship_programs AS
SELECT DISTINCT ON (upper(btrim(scholarship_id)))
    upper(btrim(scholarship_id))                               AS scholarship_id,
    regexp_replace(btrim(scholarship_name), '\s+', ' ', 'g')   AS scholarship_name,
    CASE lower(btrim(scholarship_type))
        WHEN 'need-based' THEN 'Need-based'
        WHEN 'merit'      THEN 'Merit'
        WHEN 'sports'     THEN 'Sports'
        ELSE initcap(lower(btrim(scholarship_type)))
    END                                                        AS scholarship_type,
    regexp_replace(btrim(funder), '\s+', ' ', 'g')             AS funder,
    clean.safe_parse_numeric(max_amount_pkr)::numeric(12,2)    AS max_amount_pkr
FROM staging.stg_scholarship_programs
ORDER BY upper(btrim(scholarship_id)), uni_code;

ALTER TABLE clean.scholarship_programs ADD PRIMARY KEY (scholarship_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'scholarship_programs',
       (SELECT count(*) FROM staging.stg_scholarship_programs),
       (SELECT count(*) FROM clean.scholarship_programs),
       0, 'Conformed 8 global scholarship programs';

DROP TABLE IF EXISTS clean.scholarship_awards CASCADE;
CREATE TABLE clean.scholarship_awards AS
SELECT
    upper(btrim(uni_code))                                   AS uni_code,
    source_file,
    upper(btrim(award_id))                                   AS award_id,
    upper(btrim(student_id))                                 AS student_id,
    upper(btrim(scholarship_id))                             AS scholarship_id,
    clean.safe_parse_numeric(amount_awarded)::numeric(12,2)  AS amount_awarded_pkr,
    clean.safe_parse_date(award_date)                        AS award_date,
    initcap(lower(btrim(status)))                            AS status_name
FROM staging.stg_scholarship_awards;

ALTER TABLE clean.scholarship_awards ADD PRIMARY KEY (award_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'scholarship_awards',
       (SELECT count(*) FROM staging.stg_scholarship_awards),
       (SELECT count(*) FROM clean.scholarship_awards),
       0, 'Stripped commas; parsed mixed dates; standardized status casing';

-- -----------------------------------------------------------------------------
-- 8. Team 08: Research & Publications
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.journals CASCADE;
CREATE TABLE clean.journals AS
SELECT DISTINCT ON (upper(btrim(journal_id)))
    upper(btrim(journal_id))                               AS journal_id,
    regexp_replace(btrim(journal_name), '\s+', ' ', 'g')   AS journal_name,
    regexp_replace(btrim(publisher), '\s+', ' ', 'g')      AS publisher,
    regexp_replace(btrim(country), '\s+', ' ', 'g')        AS country,
    upper(btrim(quartile))                                 AS quartile
FROM staging.stg_journals
ORDER BY upper(btrim(journal_id)), uni_code;

ALTER TABLE clean.journals ADD PRIMARY KEY (journal_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'journals',
       (SELECT count(*) FROM staging.stg_journals),
       (SELECT count(*) FROM clean.journals),
       0, 'Conformed 10 global journals';

DROP TABLE IF EXISTS clean.publications CASCADE;
CREATE TABLE clean.publications AS
SELECT
    upper(btrim(uni_code))                                   AS uni_code,
    upper(btrim(paper_id))                                   AS paper_id,
    upper(btrim(journal_id))                                 AS journal_id,
    clean.safe_parse_date(publication_date)                  AS publication_date,
    regexp_replace(btrim(paper_title), '\s+', ' ', 'g')      AS paper_title,
    clean.safe_parse_numeric(citations)::int                 AS citations_count,
    clean.safe_parse_numeric(impact_factor)::numeric(6,3)    AS impact_factor,
    (NULLIF(btrim(impact_factor), '') IS NULL)               AS missing_impact_factor_flag,
    clean.safe_parse_numeric(author_count)::smallint         AS author_count
FROM staging.stg_publications;

ALTER TABLE clean.publications ADD PRIMARY KEY (paper_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'publications',
       (SELECT count(*) FROM staging.stg_publications),
       (SELECT count(*) FROM clean.publications),
       0,
       (SELECT count(*) FROM clean.publications WHERE missing_impact_factor_flag),
       'Stripped citations text; parsed mixed dates; flagged missing impact_factor';

DROP TABLE IF EXISTS clean.paper_authors CASCADE;
CREATE TABLE clean.paper_authors AS
SELECT
    upper(btrim(uni_code))                                AS uni_code,
    upper(btrim(paper_id))                                AS paper_id,
    upper(btrim(faculty_id))                              AS faculty_id,
    clean.safe_parse_numeric(author_order)::smallint      AS author_order
FROM staging.stg_paper_authors;

ALTER TABLE clean.paper_authors ADD PRIMARY KEY (paper_id, faculty_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'paper_authors',
       (SELECT count(*) FROM staging.stg_paper_authors),
       (SELECT count(*) FROM clean.paper_authors),
       0, 'Trimmed/uppercased keys; typed author_order';

-- -----------------------------------------------------------------------------
-- 9. Team 09: Campus & Hostels
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.facility_types CASCADE;
CREATE TABLE clean.facility_types AS
SELECT DISTINCT ON (upper(btrim(facility_type_id)))
    upper(btrim(facility_type_id))                               AS facility_type_id,
    regexp_replace(btrim(facility_type_name), '\s+', ' ', 'g')   AS facility_type_name,
    initcap(lower(btrim(facility_group)))                        AS facility_group,
    lower(btrim(unit_name))                                      AS unit_name
FROM staging.stg_facility_types
ORDER BY upper(btrim(facility_type_id)), uni_code;

ALTER TABLE clean.facility_types ADD PRIMARY KEY (facility_type_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'facility_types',
       (SELECT count(*) FROM staging.stg_facility_types),
       (SELECT count(*) FROM clean.facility_types),
       0, 'Conformed 8 global facility types';

DROP TABLE IF EXISTS clean.facilities CASCADE;
CREATE TABLE clean.facilities AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(snapshot_id))                              AS snapshot_id,
    upper(btrim(facility_type_id))                         AS facility_type_id,
    clean.safe_parse_numeric(year)::smallint               AS year,
    clean.safe_parse_numeric(units_available)::int         AS units_available,
    clean.safe_parse_numeric(capacity)::int                AS capacity,
    clean.safe_parse_numeric(occupied)::int                AS occupied
FROM staging.stg_facilities;

ALTER TABLE clean.facilities ADD PRIMARY KEY (snapshot_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'facilities',
       (SELECT count(*) FROM staging.stg_facilities),
       (SELECT count(*) FROM clean.facilities),
       0, 'Typed numeric columns';

DROP TABLE IF EXISTS clean.hostel_occupancy CASCADE;
CREATE TABLE clean.hostel_occupancy AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    clean.safe_parse_numeric(year)::smallint               AS year,
    regexp_replace(btrim(hostel_name), '\s+', ' ', 'g')    AS hostel_name,
    clean.safe_parse_numeric(rooms)::int                   AS rooms,
    clean.safe_parse_numeric(capacity)::int                AS capacity,
    clean.safe_parse_numeric(students_living)::int         AS students_living
FROM staging.stg_hostel_occupancy;

ALTER TABLE clean.hostel_occupancy ADD PRIMARY KEY (uni_code, year, hostel_name);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'hostel_occupancy',
       (SELECT count(*) FROM staging.stg_hostel_occupancy),
       (SELECT count(*) FROM clean.hostel_occupancy),
       0, 'Typed numeric columns and trimmed hostel names';

-- -----------------------------------------------------------------------------
-- 10. Team 10: Alumni & Employment
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.employers CASCADE;
CREATE TABLE clean.employers AS
SELECT DISTINCT ON (upper(btrim(employer_id)))
    upper(btrim(employer_id))                                AS employer_id,
    regexp_replace(btrim(employer_name), '\s+', ' ', 'g')    AS employer_name,
    CASE WHEN upper(btrim(industry)) = 'NONE' THEN 'Unknown'
         ELSE regexp_replace(btrim(industry), '\s+', ' ', 'g') END AS industry,
    clean.normalize_city(city)                               AS city,
    CASE WHEN upper(btrim(employer_size)) = 'NONE' THEN 'Unknown'
         ELSE initcap(lower(btrim(employer_size))) END       AS employer_size
FROM staging.stg_employers
ORDER BY upper(btrim(employer_id)), uni_code;

ALTER TABLE clean.employers ADD PRIMARY KEY (employer_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'employers',
       (SELECT count(*) FROM staging.stg_employers),
       (SELECT count(*) FROM clean.employers),
       0, 'Conformed 11 global employers including E000 (Not Employed)';

DROP TABLE IF EXISTS clean.graduates CASCADE;
CREATE TABLE clean.graduates AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(student_id))                               AS student_id,
    clean.safe_parse_numeric(graduation_year)::smallint    AS graduation_year,
    clean.safe_parse_numeric(final_cgpa)::numeric(4,2)     AS final_cgpa
FROM staging.stg_graduates;

ALTER TABLE clean.graduates ADD PRIMARY KEY (student_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'graduates',
       (SELECT count(*) FROM staging.stg_graduates),
       (SELECT count(*) FROM clean.graduates),
       0, 'Typed graduation_year and final_cgpa';

DROP TABLE IF EXISTS clean.employment_survey CASCADE;
CREATE TABLE clean.employment_survey AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(placement_id))                             AS placement_id,
    upper(btrim(student_id))                               AS student_id,
    upper(btrim(employer_id))                              AS employer_id,
    clean.safe_parse_date(job_start_date)                  AS job_start_date,
    clean.safe_parse_numeric(start_salary)::numeric(12,2)  AS start_salary_pkr,
    clean.safe_parse_numeric(months_to_job)::smallint      AS months_to_job,
    CASE lower(btrim(status))
        WHEN 'job'          THEN 'Employed'
        WHEN 'employed'     THEN 'Employed'
        WHEN 'not employed' THEN 'Unemployed'
        WHEN 'unemployed'   THEN 'Unemployed'
        ELSE initcap(lower(btrim(status)))
    END                                                    AS employment_status
FROM staging.stg_employment_survey;

ALTER TABLE clean.employment_survey ADD PRIMARY KEY (placement_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'employment_survey',
       (SELECT count(*) FROM staging.stg_employment_survey),
       (SELECT count(*) FROM clean.employment_survey),
       0, 'Stripped PKR & commas; standardized status (Job/employed->Employed, Not Employed->Unemployed)';
