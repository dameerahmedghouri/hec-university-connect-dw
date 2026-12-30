-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 04: Authoritative Conformed Shared Dimensions (dw schema)
-- =============================================================================
-- Exact official spec: 12 dimensions + 10 facts + 1 bridge = 23 base tables.
-- This script owns the 5 shared dimensions:
--   1. dw.dim_university
--   2. dw.dim_date (2002-01-01..2026-12-31 + 19000101 unknown sentinel)
--   3. dw.dim_program
--   4. dw.dim_faculty
--   5. dw.dim_student (2,000 operational enrolled students enriched with graduates)
-- =============================================================================

-- Refresh analytical views, preserve warehouse tables and natural-key members
DROP VIEW IF EXISTS dw.v_alumni_employment_summary CASCADE;
DROP VIEW IF EXISTS dw.v_fee_collection_summary CASCADE;
DROP VIEW IF EXISTS dw.v_university_executive_summary CASCADE;
DROP VIEW IF EXISTS dw.v_program_dashboard CASCADE;
DROP VIEW IF EXISTS dw.v_facility_ratios CASCADE;
DROP VIEW IF EXISTS dw.v_hostel_occupancy CASCADE;



-- -----------------------------------------------------------------------------
-- 1. dw.dim_university
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_university (
    university_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    uni_code         TEXT         NOT NULL UNIQUE,
    university_name  VARCHAR(150) NOT NULL,
    city             VARCHAR(60),
    province         VARCHAR(60)
);

ALTER TABLE dw.dim_university
    ALTER COLUMN uni_code TYPE TEXT,
    ALTER COLUMN city DROP NOT NULL,
    ALTER COLUMN province DROP NOT NULL;

WITH source_uni_codes AS (
    SELECT uni_code FROM staging.stg_applicants
    UNION ALL SELECT uni_code FROM staging.stg_admission_status
    UNION ALL SELECT uni_code FROM staging.stg_programs
    UNION ALL SELECT uni_code FROM staging.stg_university_programs
    UNION ALL SELECT uni_code FROM staging.stg_faculty
    UNION ALL SELECT uni_code FROM staging.stg_faculty_yearly
    UNION ALL SELECT uni_code FROM staging.stg_course_sections
    UNION ALL SELECT uni_code FROM staging.stg_enrollments
    UNION ALL SELECT uni_code FROM staging.stg_exam_marks
    UNION ALL SELECT uni_code FROM staging.stg_grade_scale
    UNION ALL SELECT uni_code FROM staging.stg_fee_types
    UNION ALL SELECT uni_code FROM staging.stg_fee_challans
    UNION ALL SELECT uni_code FROM staging.stg_bank_payments
    UNION ALL SELECT uni_code FROM staging.stg_scholarship_programs
    UNION ALL SELECT uni_code FROM staging.stg_scholarship_awards
    UNION ALL SELECT uni_code FROM staging.stg_journals
    UNION ALL SELECT uni_code FROM staging.stg_publications
    UNION ALL SELECT uni_code FROM staging.stg_paper_authors
    UNION ALL SELECT uni_code FROM staging.stg_facility_types
    UNION ALL SELECT uni_code FROM staging.stg_facilities
    UNION ALL SELECT uni_code FROM staging.stg_hostel_occupancy
    UNION ALL SELECT uni_code FROM staging.stg_employers
    UNION ALL SELECT uni_code FROM staging.stg_graduates
    UNION ALL SELECT uni_code FROM staging.stg_employment_survey
    UNION ALL SELECT uni_code FROM staging.stg_university_metadata
), source_metadata AS (
    SELECT
        upper(btrim(uni_code)) AS uni_code,
        max(nullif(btrim(university_name), '')) AS university_name,
        max(nullif(btrim(city), '')) AS city,
        max(nullif(btrim(province), '')) AS province
    FROM staging.stg_university_metadata
    WHERE nullif(btrim(uni_code), '') IS NOT NULL
    GROUP BY upper(btrim(uni_code))
), source_codes AS (
    SELECT DISTINCT upper(btrim(uni_code)) AS uni_code
    FROM source_uni_codes
    WHERE nullif(btrim(uni_code), '') IS NOT NULL
)
INSERT INTO dw.dim_university (uni_code, university_name, city, province)
SELECT
    c.uni_code,
    coalesce(m.university_name, c.uni_code),
    m.city,
    m.province
FROM source_codes c
LEFT JOIN source_metadata m USING (uni_code)
ON CONFLICT (uni_code) DO UPDATE
SET university_name = CASE
        WHEN EXCLUDED.university_name <> EXCLUDED.uni_code
        THEN EXCLUDED.university_name
        ELSE dw.dim_university.university_name
    END,
    city = coalesce(EXCLUDED.city, dw.dim_university.city),
    province = coalesce(EXCLUDED.province, dw.dim_university.province);

-- -----------------------------------------------------------------------------
-- 2. dw.dim_date (Unknown sentinel 19000101 + 2002..2026 calendar)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_date (
    date_key        INT PRIMARY KEY,
    full_date       DATE        NOT NULL UNIQUE,
    day_of_month    SMALLINT    NOT NULL,
    month_number    SMALLINT    NOT NULL,
    month_name      VARCHAR(12) NOT NULL,
    quarter_number  SMALLINT    NOT NULL,
    calendar_year   SMALLINT    NOT NULL,
    fiscal_year     SMALLINT    NOT NULL,  -- Pakistan FY: Jul-Jun
    day_name        VARCHAR(12) NOT NULL,
    is_weekend      BOOLEAN     NOT NULL,
    is_unknown      BOOLEAN     NOT NULL DEFAULT FALSE
);

INSERT INTO dw.dim_date (
    date_key, full_date, day_of_month, month_number, month_name,
    quarter_number, calendar_year, fiscal_year, day_name, is_weekend, is_unknown
)
VALUES (
    19000101, DATE '1900-01-01', 1, 1, 'Unknown',
    0, 1900, 1900, 'Unknown', FALSE, TRUE
)
ON CONFLICT (date_key) DO NOTHING;

INSERT INTO dw.dim_date (
    date_key, full_date, day_of_month, month_number, month_name,
    quarter_number, calendar_year, fiscal_year, day_name, is_weekend, is_unknown
)
WITH source_dates AS (
    SELECT clean.safe_parse_date(dob) AS source_date FROM staging.stg_applicants
    UNION ALL SELECT clean.safe_parse_date(admission_date) FROM staging.stg_applicants
    UNION ALL SELECT clean.safe_parse_date(joining_date) FROM staging.stg_faculty
    UNION ALL SELECT clean.safe_parse_date(enroll_date) FROM staging.stg_enrollments
    UNION ALL SELECT clean.safe_parse_date(exam_date) FROM staging.stg_exam_marks
    UNION ALL SELECT clean.safe_parse_date(due_date) FROM staging.stg_fee_challans
    UNION ALL SELECT clean.safe_parse_date(payment_date) FROM staging.stg_bank_payments
    UNION ALL SELECT clean.safe_parse_date(award_date) FROM staging.stg_scholarship_awards
    UNION ALL SELECT clean.safe_parse_date(publication_date) FROM staging.stg_publications
    UNION ALL SELECT clean.safe_parse_date(job_start_date) FROM staging.stg_employment_survey
), date_bounds AS (
    SELECT greatest(current_date, coalesce(max(source_date), current_date)) AS end_date
    FROM source_dates
)
SELECT
    to_char(d, 'YYYYMMDD')::int,
    d::date,
    extract(day FROM d)::smallint,
    extract(month FROM d)::smallint,
    trim(to_char(d, 'Month')),
    extract(quarter FROM d)::smallint,
    extract(year FROM d)::smallint,
    (extract(year FROM d) + CASE WHEN extract(month FROM d) >= 7 THEN 1 ELSE 0 END)::smallint,
    trim(to_char(d, 'Day')),
    extract(isodow FROM d) IN (6, 7),
    FALSE
FROM date_bounds
CROSS JOIN LATERAL generate_series(
    DATE '2002-01-01', date_bounds.end_date, interval '1 day'
) AS g(d)
ON CONFLICT (date_key) DO NOTHING;

-- -----------------------------------------------------------------------------
-- 3. dw.dim_program (8 canonical programs; BS-CS excluded in clean layer)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_program (
    program_key         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    program_code        VARCHAR(15)  NOT NULL UNIQUE,
    program_name        VARCHAR(120) NOT NULL,
    department          VARCHAR(120) NOT NULL,
    school_name         VARCHAR(120) NOT NULL,
    degree_level        VARCHAR(10)  NOT NULL,
    duration_years      SMALLINT     NOT NULL CHECK (duration_years > 0),
    total_credit_hours  SMALLINT     NOT NULL CHECK (total_credit_hours > 0)
);

INSERT INTO dw.dim_program (
    program_code, program_name, department, school_name,
    degree_level, duration_years, total_credit_hours
)
SELECT
    program_code, program_name, department, school_name,
    degree_level, duration_years, total_credit_hours
FROM clean.programs
ORDER BY program_code
ON CONFLICT (program_code) DO UPDATE
SET program_name = EXCLUDED.program_name,
    department = EXCLUDED.department,
    school_name = EXCLUDED.school_name,
    degree_level = EXCLUDED.degree_level,
    duration_years = EXCLUDED.duration_years,
    total_credit_hours = EXCLUDED.total_credit_hours;

-- -----------------------------------------------------------------------------
-- 4. dw.dim_faculty (150 unique faculty members)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_faculty (
    faculty_key               INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faculty_id                VARCHAR(20)   NOT NULL UNIQUE,
    university_key            INT           NOT NULL REFERENCES dw.dim_university(university_key),
    full_name                 VARCHAR(120)  NOT NULL,
    gender                    VARCHAR(15)   NOT NULL,
    highest_degree            VARCHAR(20)   NOT NULL,
    designation               VARCHAR(60)   NOT NULL,
    missing_designation_flag  BOOLEAN       NOT NULL,
    department                VARCHAR(120)  NOT NULL,
    joining_date_key          INT           NOT NULL REFERENCES dw.dim_date(date_key),
    current_salary_pkr        NUMERIC(12,2) NOT NULL CHECK (current_salary_pkr >= 0)
);

INSERT INTO dw.dim_faculty (
    faculty_id, university_key, full_name, gender, highest_degree,
    designation, missing_designation_flag, department, joining_date_key, current_salary_pkr
)
SELECT
    f.faculty_id,
    u.university_key,
    f.full_name,
    f.gender,
    f.highest_degree,
    f.designation,
    f.missing_designation_flag,
    f.department,
    clean.to_date_key(f.joining_date),
    f.current_salary_pkr
FROM clean.faculty f
JOIN dw.dim_university u ON u.uni_code = f.uni_code
ORDER BY f.faculty_id
ON CONFLICT (faculty_id) DO UPDATE
SET university_key = EXCLUDED.university_key,
    full_name = EXCLUDED.full_name,
    gender = EXCLUDED.gender,
    highest_degree = EXCLUDED.highest_degree,
    designation = EXCLUDED.designation,
    missing_designation_flag = EXCLUDED.missing_designation_flag,
    department = EXCLUDED.department,
    joining_date_key = EXCLUDED.joining_date_key,
    current_salary_pkr = EXCLUDED.current_salary_pkr;

-- -----------------------------------------------------------------------------
-- 5. dw.dim_student (2,000 unique operational students across all student facts)
--    NOTE: Source applicants.csv uses APP-UNI-NNNNN with no foreign key link
--    to operational UNI-YY-NNNNN IDs, so applicant demographics live directly
--    on dw.fact_admission (zero fabricated mappings, zero orphan FKs).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_student (
    student_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id       VARCHAR(25)  NOT NULL UNIQUE,
    university_key   INT          NOT NULL REFERENCES dw.dim_university(university_key),
    admission_year   SMALLINT     NOT NULL CHECK (admission_year BETWEEN 2000 AND 2100),
    is_graduate      BOOLEAN      NOT NULL DEFAULT FALSE,
    graduation_year  SMALLINT,
    final_cgpa       NUMERIC(4,2) CHECK (final_cgpa IS NULL OR (final_cgpa BETWEEN 0 AND 4))
);

INSERT INTO dw.dim_student (
    student_id, university_key, admission_year, is_graduate, graduation_year, final_cgpa
)
WITH all_students AS (
    SELECT DISTINCT student_id FROM clean.enrollments
    UNION SELECT DISTINCT student_id FROM clean.exam_marks
    UNION SELECT DISTINCT student_id FROM clean.fee_challans
    UNION SELECT DISTINCT student_id FROM clean.scholarship_awards
    UNION SELECT DISTINCT student_id FROM clean.graduates
    UNION SELECT DISTINCT student_id FROM clean.employment_survey
)
SELECT
    s.student_id,
    u.university_key,
    (2000 + split_part(s.student_id, '-', 2)::int)::smallint AS admission_year,
    (g.student_id IS NOT NULL)                               AS is_graduate,
    g.graduation_year,
    g.final_cgpa
FROM all_students s
JOIN dw.dim_university u ON u.uni_code = split_part(s.student_id, '-', 1)
LEFT JOIN clean.graduates g ON g.student_id = s.student_id
ORDER BY s.student_id
ON CONFLICT (student_id) DO UPDATE
SET university_key = EXCLUDED.university_key,
    admission_year = EXCLUDED.admission_year,
    is_graduate = EXCLUDED.is_graduate,
    graduation_year = EXCLUDED.graduation_year,
    final_cgpa = EXCLUDED.final_cgpa;
