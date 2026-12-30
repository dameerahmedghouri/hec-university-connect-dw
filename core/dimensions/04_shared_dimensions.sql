-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 04: Authoritative Conformed Shared Dimensions (dw schema)
-- =============================================================================
-- Centralizes shared dimensions owned by Core Team to eliminate DROP/CREATE
-- conflicts across teams:
--   - dw.dim_university
--   - dw.dim_date (2002-01-01..2026-12-31 + 19000101 unknown sentinel)
--   - dw.dim_program
--   - dw.dim_faculty
--   - dw.dim_student (2,000 operational enrolled students enriched with graduates)
--   - dw.dim_applicant (2,600 applicants with demographics)
-- =============================================================================

-- Tear down dependent dw objects safely before rebuilding shared dims (full refresh)
DROP VIEW IF EXISTS dw.v_alumni_employment_summary CASCADE;
DROP VIEW IF EXISTS dw.v_fee_collection_summary CASCADE;
DROP VIEW IF EXISTS dw.v_university_executive_summary CASCADE;
DROP VIEW IF EXISTS dw.v_program_dashboard CASCADE;
DROP VIEW IF EXISTS dw.v_facility_ratios CASCADE;

DROP TABLE IF EXISTS dw.bridge_paper_author CASCADE;
DROP TABLE IF EXISTS dw.fact_alumni_placement CASCADE;
DROP TABLE IF EXISTS dw.fact_hostel_occupancy CASCADE;
DROP TABLE IF EXISTS dw.fact_facility_snapshot CASCADE;
DROP TABLE IF EXISTS dw.fact_publication CASCADE;
DROP TABLE IF EXISTS dw.fact_scholarship_award CASCADE;
DROP TABLE IF EXISTS dw.fact_fee_payment CASCADE;
DROP TABLE IF EXISTS dw.fact_exam_result CASCADE;
DROP TABLE IF EXISTS dw.fact_enrollment CASCADE;
DROP TABLE IF EXISTS dw.fact_faculty_year CASCADE;
DROP TABLE IF EXISTS dw.fact_program_offering CASCADE;
DROP TABLE IF EXISTS dw.fact_admission CASCADE;

DROP TABLE IF EXISTS dw.dim_employer CASCADE;
DROP TABLE IF EXISTS dw.dim_facility_type CASCADE;
DROP TABLE IF EXISTS dw.dim_journal CASCADE;
DROP TABLE IF EXISTS dw.dim_award_status CASCADE;
DROP TABLE IF EXISTS dw.dim_scholarship_program CASCADE;
DROP TABLE IF EXISTS dw.dim_fee_type CASCADE;
DROP TABLE IF EXISTS dw.dim_grade CASCADE;
DROP TABLE IF EXISTS dw.dim_course CASCADE;
DROP TABLE IF EXISTS dw.dim_applicant CASCADE;
DROP TABLE IF EXISTS dw.dim_student CASCADE;
DROP TABLE IF EXISTS dw.dim_faculty CASCADE;
DROP TABLE IF EXISTS dw.dim_program CASCADE;
DROP TABLE IF EXISTS dw.dim_date CASCADE;
DROP TABLE IF EXISTS dw.dim_university CASCADE;

-- -----------------------------------------------------------------------------
-- 1. dw.dim_university
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_university (
    university_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    uni_code         VARCHAR(10)  NOT NULL UNIQUE,
    university_name  VARCHAR(150) NOT NULL,
    city             VARCHAR(60)  NOT NULL,
    province         VARCHAR(60)  NOT NULL
);

INSERT INTO dw.dim_university (uni_code, university_name, city, province) VALUES
    ('KU',   'University of Karachi',                           'Karachi',   'Sindh'),
    ('MUET', 'Mehran University of Engineering and Technology', 'Jamshoro',  'Sindh'),
    ('NED',  'NED University of Engineering and Technology',    'Karachi',   'Sindh'),
    ('NUST', 'National University of Sciences and Technology',  'Islamabad', 'Islamabad Capital Territory'),
    ('QAU',  'Quaid-i-Azam University',                         'Islamabad', 'Islamabad Capital Territory');

-- -----------------------------------------------------------------------------
-- 2. dw.dim_date (Unknown sentinel 19000101 + 2002..2026 calendar)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_date (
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
);

INSERT INTO dw.dim_date (
    date_key, full_date, day_of_month, month_number, month_name,
    quarter_number, calendar_year, fiscal_year, day_name, is_weekend, is_unknown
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
FROM generate_series(DATE '2002-01-01', DATE '2026-12-31', interval '1 day') AS g(d);

-- -----------------------------------------------------------------------------
-- 3. dw.dim_program (8 canonical programs; BS-CS excluded in clean layer)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_program (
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
ORDER BY program_code;

-- -----------------------------------------------------------------------------
-- 4. dw.dim_faculty (150 unique faculty members)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_faculty (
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
ORDER BY f.faculty_id;

-- -----------------------------------------------------------------------------
-- 5. dw.dim_student (2,000 unique operational students across all student facts)
--    NOTE: Source applicants.csv uses APP-UNI-NNNNN with no foreign key link
--    to operational UNI-YY-NNNNN IDs, so dim_student is conformed from the
--    authoritative union of operational student_ids and enriched with graduates.
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_student (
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
ORDER BY s.student_id;

-- -----------------------------------------------------------------------------
-- 6. dw.dim_applicant (2,600 unique admission applicants with demographics)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.dim_applicant (
    applicant_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    applicant_id    VARCHAR(25)  NOT NULL UNIQUE,
    university_key  INT          NOT NULL REFERENCES dw.dim_university(university_key),
    full_name       VARCHAR(120) NOT NULL,
    gender          VARCHAR(15)  NOT NULL,
    dob_date_key    INT          NOT NULL REFERENCES dw.dim_date(date_key),
    home_city       VARCHAR(60)  NOT NULL,
    home_province   VARCHAR(60)  NOT NULL,
    home_area_type  VARCHAR(20)  NOT NULL
);

INSERT INTO dw.dim_applicant (
    applicant_id, university_key, full_name, gender, dob_date_key,
    home_city, home_province, home_area_type
)
SELECT
    a.applicant_id,
    u.university_key,
    a.full_name,
    a.gender,
    clean.to_date_key(a.dob),
    a.home_city,
    a.home_province,
    a.home_area_type
FROM clean.applicants a
JOIN dw.dim_university u ON u.uni_code = a.uni_code
ORDER BY a.applicant_id;
