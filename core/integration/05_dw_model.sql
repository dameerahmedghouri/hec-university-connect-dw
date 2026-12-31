-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 05: Domain Dimensions, Fact Tables & Bridge (dw)
-- =============================================================================
-- Exact official spec: 12 dimensions + 10 facts + 1 bridge = 23 base tables.
-- Persistent tables use natural/grain-key upserts for recurring loads.
--   5 shared dimensions (in 04_shared_dimensions.sql)
--   7 domain dimensions (here)
--  10 fact tables (here)
--   1 bridge table (here)
--   Reporting measures are defined in Power BI from these base tables.
-- =============================================================================

-- =============================================================================
-- PART A: 7 DOMAIN DIMENSIONS
-- =============================================================================

CREATE TEMP TABLE IF NOT EXISTS scd_run_before (
    dimension_name TEXT NOT NULL,
    natural_key TEXT NOT NULL,
    surrogate_key TEXT NOT NULL,
    was_current BOOLEAN NOT NULL,
    attributes JSONB NOT NULL,
    PRIMARY KEY (dimension_name, surrogate_key)
) ON COMMIT PRESERVE ROWS;

-- Team 04: Courses (11 canonical courses)
CREATE TABLE IF NOT EXISTS dw.dim_course (
    course_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_code     VARCHAR(20)  NOT NULL UNIQUE,
    course_name     VARCHAR(150) NOT NULL,
    program_key     INT          NOT NULL REFERENCES dw.dim_program(program_key),
    credit_hours    SMALLINT     NOT NULL CHECK (credit_hours > 0),
    course_type     VARCHAR(30)  NOT NULL,
    semester_level  SMALLINT     NOT NULL CHECK (semester_level > 0)
);
INSERT INTO scd_run_before
SELECT 'dim_course', d.course_code, d.course_key::text, TRUE, to_jsonb(d)
FROM dw.dim_course d
ON CONFLICT DO NOTHING;

INSERT INTO dw.dim_course (
    course_code, course_name, program_key, credit_hours, course_type, semester_level
)
SELECT DISTINCT ON (cs.course_code)
    cs.course_code,
    cs.course_name,
    p.program_key,
    cs.credit_hours,
    cs.course_type,
    cs.semester_level
FROM clean.course_sections cs
JOIN dw.dim_program p ON p.program_code = cs.program_code AND p.is_current
ORDER BY cs.course_code, cs.uni_code
ON CONFLICT (course_code) DO UPDATE
SET course_name = EXCLUDED.course_name,
    program_key = EXCLUDED.program_key,
    credit_hours = EXCLUDED.credit_hours,
    course_type = EXCLUDED.course_type,
    semester_level = EXCLUDED.semester_level
WHERE ROW(dw.dim_course.course_name, dw.dim_course.program_key,
          dw.dim_course.credit_hours, dw.dim_course.course_type,
          dw.dim_course.semester_level)
      IS DISTINCT FROM
      ROW(EXCLUDED.course_name, EXCLUDED.program_key, EXCLUDED.credit_hours,
          EXCLUDED.course_type, EXCLUDED.semester_level);

-- Team 05: Grade Scale (10 grades: A+..F)
CREATE TABLE IF NOT EXISTS dw.dim_grade (
    grade_key      SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    grade_code     VARCHAR(10)  NOT NULL UNIQUE,
    min_marks      SMALLINT     NOT NULL,
    max_marks      SMALLINT     NOT NULL,
    grade_points   NUMERIC(4,2) NOT NULL CHECK (grade_points BETWEEN 0 AND 4),
    result_status  VARCHAR(10)  NOT NULL CHECK (result_status IN ('PASS', 'FAIL'))
);
INSERT INTO scd_run_before
SELECT 'dim_grade', d.grade_code, d.grade_key::text, TRUE, to_jsonb(d)
FROM dw.dim_grade d
ON CONFLICT DO NOTHING;

INSERT INTO dw.dim_grade (grade_code, min_marks, max_marks, grade_points, result_status)
SELECT grade_code, min_marks, max_marks, grade_points, result_status
FROM clean.grade_scale
ORDER BY min_marks DESC
ON CONFLICT (grade_code) DO UPDATE
SET min_marks = EXCLUDED.min_marks,
    max_marks = EXCLUDED.max_marks,
    grade_points = EXCLUDED.grade_points,
    result_status = EXCLUDED.result_status
WHERE ROW(dw.dim_grade.min_marks, dw.dim_grade.max_marks,
          dw.dim_grade.grade_points, dw.dim_grade.result_status)
      IS DISTINCT FROM
      ROW(EXCLUDED.min_marks, EXCLUDED.max_marks,
          EXCLUDED.grade_points, EXCLUDED.result_status);

-- Team 06: Fee Types (6 types)
CREATE TABLE IF NOT EXISTS dw.dim_fee_type (
    fee_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fee_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    fee_type_name  VARCHAR(100) NOT NULL,
    fee_category   VARCHAR(50)  NOT NULL,
    is_refundable  BOOLEAN      NOT NULL
);
INSERT INTO scd_run_before
SELECT 'dim_fee_type', d.fee_type_id, d.fee_type_key::text, TRUE, to_jsonb(d)
FROM dw.dim_fee_type d
ON CONFLICT DO NOTHING;

INSERT INTO dw.dim_fee_type (fee_type_id, fee_type_name, fee_category, is_refundable)
SELECT fee_type_id, fee_type_name, fee_category, is_refundable
FROM clean.fee_types
ORDER BY fee_type_id
ON CONFLICT (fee_type_id) DO UPDATE
SET fee_type_name = EXCLUDED.fee_type_name,
    fee_category = EXCLUDED.fee_category,
    is_refundable = EXCLUDED.is_refundable
WHERE ROW(dw.dim_fee_type.fee_type_name, dw.dim_fee_type.fee_category,
          dw.dim_fee_type.is_refundable)
      IS DISTINCT FROM
      ROW(EXCLUDED.fee_type_name, EXCLUDED.fee_category,
          EXCLUDED.is_refundable);

-- Team 07: Scholarships (8 schemes)
CREATE TABLE IF NOT EXISTS dw.dim_scholarship (
    scholarship_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scholarship_id    VARCHAR(10)   NOT NULL,
    scholarship_name  VARCHAR(150)  NOT NULL,
    scholarship_type  VARCHAR(30)   NOT NULL,
    funder            VARCHAR(80)   NOT NULL,
    max_amount_pkr    NUMERIC(12,2) NOT NULL CHECK (max_amount_pkr > 0),
    effective_from    DATE          NOT NULL DEFAULT DATE '1900-01-01',
    effective_to      DATE,
    is_current        BOOLEAN       NOT NULL DEFAULT TRUE,
    record_hash       TEXT
);

ALTER TABLE dw.dim_scholarship
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT;
ALTER TABLE dw.dim_scholarship ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_scholarship
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_scholarship
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_scholarship'::regclass
          AND conname = 'ck_dim_scholarship_effective_range'
    ) THEN
        ALTER TABLE dw.dim_scholarship
            ADD CONSTRAINT ck_dim_scholarship_effective_range
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_scholarship DROP CONSTRAINT IF EXISTS dim_scholarship_scholarship_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_scholarship_current
    ON dw.dim_scholarship (scholarship_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_scholarship_nk_effective
    ON dw.dim_scholarship (scholarship_id, effective_from, effective_to);
INSERT INTO scd_run_before
SELECT 'dim_scholarship', d.scholarship_id, d.scholarship_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current','record_hash']
FROM dw.dim_scholarship d
ON CONFLICT DO NOTHING;

UPDATE dw.dim_scholarship d
SET effective_to = CURRENT_DATE - 1, is_current = FALSE
FROM clean.scholarship_programs s
WHERE d.scholarship_id = s.scholarship_id AND d.is_current
  AND ROW(d.scholarship_name, d.scholarship_type, d.funder, d.max_amount_pkr)
      IS DISTINCT FROM ROW(s.scholarship_name, s.scholarship_type,
                           s.funder, s.max_amount_pkr);

INSERT INTO dw.dim_scholarship (
    scholarship_id, scholarship_name, scholarship_type, funder,
    max_amount_pkr, effective_from, is_current, record_hash
)
SELECT s.scholarship_id, s.scholarship_name, s.scholarship_type,
       s.funder, s.max_amount_pkr,
       CASE WHEN EXISTS (
           SELECT 1 FROM dw.dim_scholarship d WHERE d.scholarship_id=s.scholarship_id
       ) THEN CURRENT_DATE ELSE DATE '1900-01-01' END,
       TRUE,
       md5(jsonb_build_array(s.scholarship_name, s.scholarship_type,
                             s.funder, s.max_amount_pkr)::text)
FROM clean.scholarship_programs s
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_scholarship d
    WHERE d.scholarship_id=s.scholarship_id AND d.is_current
);

-- Team 08: Journals (10 journals)
CREATE TABLE IF NOT EXISTS dw.dim_journal (
    journal_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    journal_id    VARCHAR(10)  NOT NULL,
    journal_name  VARCHAR(200) NOT NULL,
    publisher     VARCHAR(120) NOT NULL,
    country       VARCHAR(60)  NOT NULL,
    quartile      VARCHAR(5)   NOT NULL CHECK (quartile IN ('Q1', 'Q2', 'Q3', 'Q4')),
    effective_from DATE         NOT NULL DEFAULT DATE '1900-01-01',
    effective_to   DATE,
    is_current     BOOLEAN      NOT NULL DEFAULT TRUE,
    record_hash    TEXT
);

ALTER TABLE dw.dim_journal
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT;
ALTER TABLE dw.dim_journal ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_journal
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_journal
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_journal'::regclass
          AND conname = 'ck_dim_journal_effective_range'
    ) THEN
        ALTER TABLE dw.dim_journal
            ADD CONSTRAINT ck_dim_journal_effective_range
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_journal DROP CONSTRAINT IF EXISTS dim_journal_journal_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_journal_current
    ON dw.dim_journal (journal_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_journal_nk_effective
    ON dw.dim_journal (journal_id, effective_from, effective_to);
INSERT INTO scd_run_before
SELECT 'dim_journal', d.journal_id, d.journal_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current','record_hash']
FROM dw.dim_journal d
ON CONFLICT DO NOTHING;

UPDATE dw.dim_journal d
SET journal_name = s.journal_name,
    publisher = s.publisher,
    country = s.country
FROM clean.journals s
WHERE d.journal_id=s.journal_id
  AND ROW(d.journal_name, d.publisher, d.country)
      IS DISTINCT FROM ROW(s.journal_name, s.publisher, s.country);
UPDATE dw.dim_journal d
SET effective_to = CURRENT_DATE - 1, is_current = FALSE
FROM clean.journals s
WHERE d.journal_id=s.journal_id AND d.is_current AND d.quartile IS DISTINCT FROM s.quartile;
INSERT INTO dw.dim_journal (
    journal_id, journal_name, publisher, country, quartile,
    effective_from, is_current, record_hash
)
SELECT s.journal_id, s.journal_name, s.publisher, s.country, s.quartile,
       CASE WHEN EXISTS (
           SELECT 1 FROM dw.dim_journal d WHERE d.journal_id=s.journal_id
       ) THEN CURRENT_DATE ELSE DATE '1900-01-01' END,
       TRUE, md5(jsonb_build_array(s.quartile)::text)
FROM clean.journals s
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_journal d WHERE d.journal_id=s.journal_id AND d.is_current
);

-- Team 09: Facility Types (8 types)
CREATE TABLE IF NOT EXISTS dw.dim_facility_type (
    facility_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    facility_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    facility_type_name  VARCHAR(120) NOT NULL,
    facility_group      VARCHAR(40)  NOT NULL,
    unit_name           VARCHAR(30)  NOT NULL
);
INSERT INTO scd_run_before
SELECT 'dim_facility_type', d.facility_type_id, d.facility_type_key::text, TRUE,
       to_jsonb(d)
FROM dw.dim_facility_type d
ON CONFLICT DO NOTHING;

INSERT INTO dw.dim_facility_type (
    facility_type_id, facility_type_name, facility_group, unit_name
)
SELECT facility_type_id, facility_type_name, facility_group, unit_name
FROM clean.facility_types
ORDER BY facility_type_id
ON CONFLICT (facility_type_id) DO UPDATE
SET facility_type_name = EXCLUDED.facility_type_name,
    facility_group = EXCLUDED.facility_group,
    unit_name = EXCLUDED.unit_name
WHERE ROW(dw.dim_facility_type.facility_type_name,
          dw.dim_facility_type.facility_group, dw.dim_facility_type.unit_name)
      IS DISTINCT FROM
      ROW(EXCLUDED.facility_type_name, EXCLUDED.facility_group, EXCLUDED.unit_name);

-- Team 10: Employers (11 employers incl. E000 Not Employed)
CREATE TABLE IF NOT EXISTS dw.dim_employer (
    employer_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id    VARCHAR(10)  NOT NULL,
    employer_name  VARCHAR(150) NOT NULL,
    industry       VARCHAR(80)  NOT NULL,
    city           VARCHAR(60)  NOT NULL,
    employer_size  VARCHAR(30)  NOT NULL,
    effective_from DATE         NOT NULL DEFAULT DATE '1900-01-01',
    effective_to   DATE,
    is_current     BOOLEAN      NOT NULL DEFAULT TRUE,
    record_hash    TEXT
);

ALTER TABLE dw.dim_employer
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT;
ALTER TABLE dw.dim_employer ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_employer
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_employer
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_employer'::regclass
          AND conname = 'ck_dim_employer_effective_range'
    ) THEN
        ALTER TABLE dw.dim_employer
            ADD CONSTRAINT ck_dim_employer_effective_range
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_employer DROP CONSTRAINT IF EXISTS dim_employer_employer_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_employer_current
    ON dw.dim_employer (employer_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_employer_nk_effective
    ON dw.dim_employer (employer_id, effective_from, effective_to);
CREATE INDEX IF NOT EXISTS ix_dim_employer_city
    ON dw.dim_employer (city);
INSERT INTO scd_run_before
SELECT 'dim_employer', d.employer_id, d.employer_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current','record_hash']
FROM dw.dim_employer d
ON CONFLICT DO NOTHING;

UPDATE dw.dim_employer d
SET employer_name=s.employer_name
FROM clean.employers s
WHERE d.employer_id=s.employer_id
  AND d.employer_name IS DISTINCT FROM s.employer_name;
UPDATE dw.dim_employer d
SET effective_to=CURRENT_DATE - 1, is_current=FALSE
FROM clean.employers s
WHERE d.employer_id=s.employer_id AND d.is_current
  AND ROW(d.industry, d.city, d.employer_size)
      IS DISTINCT FROM ROW(s.industry, s.city, s.employer_size);
INSERT INTO dw.dim_employer (
    employer_id, employer_name, industry, city, employer_size,
    effective_from, is_current, record_hash
)
SELECT s.employer_id, s.employer_name, s.industry, s.city, s.employer_size,
       CASE WHEN EXISTS (
           SELECT 1 FROM dw.dim_employer d WHERE d.employer_id=s.employer_id
       ) THEN CURRENT_DATE ELSE DATE '1900-01-01' END,
       TRUE, md5(jsonb_build_array(s.industry, s.city, s.employer_size)::text)
FROM clean.employers s
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_employer d WHERE d.employer_id=s.employer_id AND d.is_current
);

-- =============================================================================
-- PART B: 10 FACT TABLES + 1 BRIDGE TABLE
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Team 01: fact_admission (Grain: 1 row per applicant)
--    Stores applicant demographics directly because source APP-UNI-NNNNN IDs
--    have no cross-walk column to operational UNI-YY-NNNNN student_ids.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_admission (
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
JOIN LATERAL (
    SELECT p.program_key
    FROM dw.dim_program p
    WHERE p.program_code = a.program_code
      AND p.effective_from <= a.admission_date
      AND (p.effective_to IS NULL OR p.effective_to >= a.admission_date)
    ORDER BY p.effective_from DESC, p.program_key DESC
    LIMIT 1
) p ON TRUE
ON CONFLICT (applicant_id) DO UPDATE
SET full_name = EXCLUDED.full_name,
    gender = EXCLUDED.gender,
    dob_date_key = EXCLUDED.dob_date_key,
    home_city = EXCLUDED.home_city,
    home_province = EXCLUDED.home_province,
    home_area_type = EXCLUDED.home_area_type,
    university_key = EXCLUDED.university_key,
    program_key = EXCLUDED.program_key,
    admission_date_key = EXCLUDED.admission_date_key,
    admission_status = EXCLUDED.admission_status,
    is_admitted = EXCLUDED.is_admitted,
    merit_no = EXCLUDED.merit_no,
    entry_test_marks = EXCLUDED.entry_test_marks
WHERE ROW(dw.fact_admission.full_name, dw.fact_admission.gender,
          dw.fact_admission.dob_date_key, dw.fact_admission.home_city,
          dw.fact_admission.home_province, dw.fact_admission.home_area_type,
          dw.fact_admission.university_key, dw.fact_admission.program_key,
          dw.fact_admission.admission_date_key, dw.fact_admission.admission_status,
          dw.fact_admission.is_admitted, dw.fact_admission.merit_no,
          dw.fact_admission.entry_test_marks)
      IS DISTINCT FROM
      ROW(EXCLUDED.full_name, EXCLUDED.gender, EXCLUDED.dob_date_key,
          EXCLUDED.home_city, EXCLUDED.home_province, EXCLUDED.home_area_type,
          EXCLUDED.university_key, EXCLUDED.program_key, EXCLUDED.admission_date_key,
          EXCLUDED.admission_status, EXCLUDED.is_admitted, EXCLUDED.merit_no,
          EXCLUDED.entry_test_marks);

CREATE INDEX IF NOT EXISTS ix_fact_adm_uni  ON dw.fact_admission(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_adm_prog ON dw.fact_admission(program_key);
CREATE INDEX IF NOT EXISTS ix_fact_adm_date ON dw.fact_admission(admission_date_key);
CREATE INDEX IF NOT EXISTS ix_fact_adm_dob  ON dw.fact_admission(dob_date_key);

-- -----------------------------------------------------------------------------
-- 2. Team 02: fact_program_offering (Grain: 1 row per university x program x year)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_program_offering (
    offering_key     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    university_key   INT      NOT NULL REFERENCES dw.dim_university(university_key),
    program_key      INT      NOT NULL REFERENCES dw.dim_program(program_key),
    program_code     VARCHAR(15) NOT NULL,
    academic_year    SMALLINT NOT NULL,
    seats            INT      NOT NULL CHECK (seats >= 0),
    enrolled_count   INT      NOT NULL CHECK (enrolled_count >= 0),
    courses_offered  INT      NOT NULL CHECK (courses_offered >= 0),
    CONSTRAINT uq_program_offering UNIQUE (university_key, program_code, academic_year)
);

ALTER TABLE dw.fact_program_offering
    ADD COLUMN IF NOT EXISTS program_code VARCHAR(15);
UPDATE dw.fact_program_offering f
SET program_code = p.program_code
FROM dw.dim_program p
WHERE p.program_key = f.program_key AND f.program_code IS NULL;
ALTER TABLE dw.fact_program_offering ALTER COLUMN program_code SET NOT NULL;
ALTER TABLE dw.fact_program_offering DROP CONSTRAINT IF EXISTS uq_program_offering;
CREATE UNIQUE INDEX IF NOT EXISTS uq_fact_program_offering_source_grain
    ON dw.fact_program_offering (university_key, program_code, academic_year);

INSERT INTO dw.fact_program_offering (
    university_key, program_key, program_code, academic_year, seats,
    enrolled_count, courses_offered
)
SELECT
    u.university_key,
    p.program_key,
    up.program_code,
    up.year,
    up.seats,
    up.enrolled_count,
    up.courses_offered
FROM clean.university_programs up
JOIN dw.dim_university u ON u.uni_code = up.uni_code
JOIN LATERAL (
    SELECT p.program_key
    FROM dw.dim_program p
    WHERE p.program_code = up.program_code
      AND p.effective_from <= make_date(up.year::int, 12, 31)
      AND (p.effective_to IS NULL OR p.effective_to >= make_date(up.year::int, 12, 31))
    ORDER BY p.effective_from DESC, p.program_key DESC
    LIMIT 1
) p ON TRUE
ON CONFLICT (university_key, program_code, academic_year) DO UPDATE
SET program_key = EXCLUDED.program_key,
    seats = EXCLUDED.seats,
    enrolled_count = EXCLUDED.enrolled_count,
    courses_offered = EXCLUDED.courses_offered
WHERE ROW(dw.fact_program_offering.program_key, dw.fact_program_offering.seats,
          dw.fact_program_offering.enrolled_count, dw.fact_program_offering.courses_offered)
      IS DISTINCT FROM
      ROW(EXCLUDED.program_key, EXCLUDED.seats, EXCLUDED.enrolled_count,
          EXCLUDED.courses_offered);

CREATE INDEX IF NOT EXISTS ix_fact_po_uni  ON dw.fact_program_offering(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_po_prog ON dw.fact_program_offering(program_key);

-- -----------------------------------------------------------------------------
-- 3. Team 03: fact_faculty_year (Grain: 1 row per faculty x year)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_faculty_year (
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
JOIN LATERAL (
    SELECT f.faculty_key
    FROM dw.dim_faculty f
    WHERE f.faculty_id = fy.faculty_id
      AND f.effective_from <= make_date(fy.year::int, 12, 31)
      AND (f.effective_to IS NULL OR f.effective_to >= make_date(fy.year::int, 12, 31))
    ORDER BY f.effective_from DESC, f.faculty_key DESC
    LIMIT 1
) f ON TRUE
JOIN dw.dim_university u ON u.uni_code = fy.uni_code
ON CONFLICT (faculty_year_id) DO UPDATE
SET faculty_key = EXCLUDED.faculty_key,
    university_key = EXCLUDED.university_key,
    academic_year = EXCLUDED.academic_year,
    salary_pkr = EXCLUDED.salary_pkr,
    courses_taught = EXCLUDED.courses_taught,
    years_experience = EXCLUDED.years_experience
WHERE ROW(dw.fact_faculty_year.faculty_key, dw.fact_faculty_year.university_key,
          dw.fact_faculty_year.academic_year, dw.fact_faculty_year.salary_pkr,
          dw.fact_faculty_year.courses_taught, dw.fact_faculty_year.years_experience)
      IS DISTINCT FROM
      ROW(EXCLUDED.faculty_key, EXCLUDED.university_key, EXCLUDED.academic_year,
          EXCLUDED.salary_pkr, EXCLUDED.courses_taught, EXCLUDED.years_experience);

CREATE INDEX IF NOT EXISTS ix_fact_fy_uni ON dw.fact_faculty_year(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_fy_fac ON dw.fact_faculty_year(faculty_key);

-- -----------------------------------------------------------------------------
-- 4. Team 04: fact_enrollment (Grain: 1 row per enrollment / student x section)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_enrollment (
    enrollment_key          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    enrollment_id           VARCHAR(25)  NOT NULL UNIQUE,
    section_id              VARCHAR(25)  NOT NULL,
    student_key             INT          NOT NULL REFERENCES dw.dim_student(student_key),
    university_key          INT          NOT NULL REFERENCES dw.dim_university(university_key),
    course_key              INT          NOT NULL REFERENCES dw.dim_course(course_key),
    program_key             INT          NOT NULL REFERENCES dw.dim_program(program_key),
    faculty_key             INT          NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    enroll_date_key         INT          NOT NULL REFERENCES dw.dim_date(date_key),
    semester_code           VARCHAR(20)  NOT NULL,
    credit_hours            SMALLINT     NOT NULL CHECK (credit_hours > 0),
    attendance_percent      NUMERIC(5,2) NOT NULL CHECK (attendance_percent BETWEEN 0 AND 100),
    attendance_capped_flag  BOOLEAN      NOT NULL
);

INSERT INTO dw.fact_enrollment (
    enrollment_id, section_id, student_key, university_key, course_key,
    program_key, faculty_key, enroll_date_key, semester_code,
    credit_hours, attendance_percent, attendance_capped_flag
)
SELECT
    e.enrollment_id,
    cs.section_id,
    s.student_key,
    u.university_key,
    c.course_key,
    p.program_key,
    f.faculty_key,
    clean.to_date_key(e.enroll_date),
    cs.semester_code,
    cs.credit_hours,
    e.attendance_percent,
    e.attendance_capped_flag
FROM clean.enrollments e
JOIN clean.course_sections cs ON cs.section_id = e.section_id
JOIN LATERAL (
    SELECT s.student_key
    FROM dw.dim_student s
    WHERE s.student_id = e.student_id
      AND s.effective_from <= e.enroll_date
      AND (s.effective_to IS NULL OR s.effective_to >= e.enroll_date)
    ORDER BY s.effective_from DESC, s.student_key DESC
    LIMIT 1
) s ON TRUE
JOIN dw.dim_university u      ON u.uni_code = e.uni_code
JOIN dw.dim_course c          ON c.course_code = cs.course_code
JOIN LATERAL (
    SELECT p.program_key
    FROM dw.dim_program p
    WHERE p.program_code = cs.program_code
      AND p.effective_from <= e.enroll_date
      AND (p.effective_to IS NULL OR p.effective_to >= e.enroll_date)
    ORDER BY p.effective_from DESC, p.program_key DESC
    LIMIT 1
) p ON TRUE
JOIN LATERAL (
    SELECT f.faculty_key
    FROM dw.dim_faculty f
    WHERE f.faculty_id = cs.faculty_id
      AND f.effective_from <= e.enroll_date
      AND (f.effective_to IS NULL OR f.effective_to >= e.enroll_date)
    ORDER BY f.effective_from DESC, f.faculty_key DESC
    LIMIT 1
) f ON TRUE
ON CONFLICT (enrollment_id) DO UPDATE
SET section_id = EXCLUDED.section_id,
    student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    course_key = EXCLUDED.course_key,
    program_key = EXCLUDED.program_key,
    faculty_key = EXCLUDED.faculty_key,
    enroll_date_key = EXCLUDED.enroll_date_key,
    semester_code = EXCLUDED.semester_code,
    credit_hours = EXCLUDED.credit_hours,
    attendance_percent = EXCLUDED.attendance_percent,
    attendance_capped_flag = EXCLUDED.attendance_capped_flag
WHERE ROW(dw.fact_enrollment.section_id, dw.fact_enrollment.student_key,
          dw.fact_enrollment.university_key, dw.fact_enrollment.course_key,
          dw.fact_enrollment.program_key, dw.fact_enrollment.faculty_key,
          dw.fact_enrollment.enroll_date_key, dw.fact_enrollment.semester_code,
          dw.fact_enrollment.credit_hours, dw.fact_enrollment.attendance_percent,
          dw.fact_enrollment.attendance_capped_flag)
      IS DISTINCT FROM
      ROW(EXCLUDED.section_id, EXCLUDED.student_key, EXCLUDED.university_key,
          EXCLUDED.course_key, EXCLUDED.program_key, EXCLUDED.faculty_key,
          EXCLUDED.enroll_date_key, EXCLUDED.semester_code, EXCLUDED.credit_hours,
          EXCLUDED.attendance_percent, EXCLUDED.attendance_capped_flag);

CREATE INDEX IF NOT EXISTS ix_fact_enr_stu    ON dw.fact_enrollment(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_uni    ON dw.fact_enrollment(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_course ON dw.fact_enrollment(course_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_fac    ON dw.fact_enrollment(faculty_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_program ON dw.fact_enrollment(program_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_date    ON dw.fact_enrollment(enroll_date_key);

-- -----------------------------------------------------------------------------
-- 5. Team 05: fact_exam_result (Grain: 1 row per student x course x semester)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_exam_result (
    result_key           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    result_id            VARCHAR(25)  NOT NULL UNIQUE,
    student_key          INT          NOT NULL REFERENCES dw.dim_student(student_key),
    university_key       INT          NOT NULL REFERENCES dw.dim_university(university_key),
    course_key           INT          NOT NULL REFERENCES dw.dim_course(course_key),
    program_key          INT          NOT NULL REFERENCES dw.dim_program(program_key),
    exam_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    grade_key            SMALLINT     NOT NULL REFERENCES dw.dim_grade(grade_key),
    semester_code        VARCHAR(20)  NOT NULL,
    midterm_marks        NUMERIC(5,2) NOT NULL CHECK (midterm_marks BETWEEN 0 AND 30),
    final_marks          NUMERIC(5,2) CHECK (final_marks IS NULL OR final_marks BETWEEN 0 AND 50),
    assignment_marks     NUMERIC(5,2) NOT NULL CHECK (assignment_marks BETWEEN 0 AND 20),
    total_marks          NUMERIC(5,2) NOT NULL CHECK (total_marks BETWEEN 0 AND 100),
    grade_points         NUMERIC(4,2) NOT NULL CHECK (grade_points BETWEEN 0 AND 4),
    pass_flag            SMALLINT     NOT NULL CHECK (pass_flag IN (0, 1)),
    midterm_capped_flag  BOOLEAN      NOT NULL,
    final_absent_flag    BOOLEAN      NOT NULL
);
ALTER TABLE dw.fact_exam_result
    DROP CONSTRAINT IF EXISTS uq_exam_grain;

INSERT INTO dw.fact_exam_result (
    result_id, student_key, university_key, course_key, program_key,
    exam_date_key, grade_key, semester_code,
    midterm_marks, final_marks, assignment_marks, total_marks,
    grade_points, pass_flag, midterm_capped_flag, final_absent_flag
)
SELECT
    em.result_id,
    s.student_key,
    u.university_key,
    c.course_key,
    program_version.program_key,
    clean.to_date_key(em.exam_date),
    g.grade_key,
    em.semester_code,
    em.midterm_marks,
    em.final_marks,
    em.assignment_marks,
    em.total_marks,
    g.grade_points,
    CASE WHEN g.result_status = 'PASS' THEN 1 ELSE 0 END,
    em.midterm_capped_flag,
    em.final_absent_flag
FROM clean.exam_marks em
JOIN LATERAL (
    SELECT s.student_key
    FROM dw.dim_student s
    WHERE s.student_id = em.student_id
      AND s.effective_from <= em.exam_date
      AND (s.effective_to IS NULL OR s.effective_to >= em.exam_date)
    ORDER BY s.effective_from DESC, s.student_key DESC
    LIMIT 1
) s ON TRUE
JOIN dw.dim_university u ON u.uni_code = em.uni_code
JOIN dw.dim_course c     ON c.course_code = em.course_code
JOIN LATERAL (
    SELECT p.program_key
    FROM clean.course_sections cs
    JOIN dw.dim_program p ON p.program_code = cs.program_code
    WHERE cs.uni_code = em.uni_code AND cs.course_code = em.course_code
      AND p.effective_from <= em.exam_date
      AND (p.effective_to IS NULL OR p.effective_to >= em.exam_date)
    ORDER BY cs.program_code, p.effective_from DESC, p.program_key DESC
    LIMIT 1
) program_version ON TRUE
JOIN dw.dim_grade g      ON floor(em.total_marks) BETWEEN g.min_marks AND g.max_marks
ON CONFLICT (result_id) DO UPDATE
SET result_id = EXCLUDED.result_id,
    university_key = EXCLUDED.university_key,
    program_key = EXCLUDED.program_key,
    exam_date_key = EXCLUDED.exam_date_key,
    grade_key = EXCLUDED.grade_key,
    midterm_marks = EXCLUDED.midterm_marks,
    final_marks = EXCLUDED.final_marks,
    assignment_marks = EXCLUDED.assignment_marks,
    total_marks = EXCLUDED.total_marks,
    grade_points = EXCLUDED.grade_points,
    pass_flag = EXCLUDED.pass_flag,
    midterm_capped_flag = EXCLUDED.midterm_capped_flag,
    final_absent_flag = EXCLUDED.final_absent_flag
WHERE ROW(dw.fact_exam_result.student_key, dw.fact_exam_result.university_key,
          dw.fact_exam_result.course_key, dw.fact_exam_result.program_key,
          dw.fact_exam_result.exam_date_key, dw.fact_exam_result.grade_key,
          dw.fact_exam_result.semester_code, dw.fact_exam_result.midterm_marks,
          dw.fact_exam_result.final_marks, dw.fact_exam_result.assignment_marks,
          dw.fact_exam_result.total_marks, dw.fact_exam_result.grade_points,
          dw.fact_exam_result.pass_flag, dw.fact_exam_result.midterm_capped_flag,
          dw.fact_exam_result.final_absent_flag)
      IS DISTINCT FROM
      ROW(EXCLUDED.student_key, EXCLUDED.university_key, EXCLUDED.course_key,
          EXCLUDED.program_key, EXCLUDED.exam_date_key, EXCLUDED.grade_key,
          EXCLUDED.semester_code, EXCLUDED.midterm_marks, EXCLUDED.final_marks,
          EXCLUDED.assignment_marks, EXCLUDED.total_marks, EXCLUDED.grade_points,
          EXCLUDED.pass_flag, EXCLUDED.midterm_capped_flag, EXCLUDED.final_absent_flag);

CREATE INDEX IF NOT EXISTS ix_fact_exam_stu    ON dw.fact_exam_result(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_uni    ON dw.fact_exam_result(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_course ON dw.fact_exam_result(course_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_grade  ON dw.fact_exam_result(grade_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_program ON dw.fact_exam_result(program_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_date    ON dw.fact_exam_result(exam_date_key);

-- -----------------------------------------------------------------------------
-- 6. Team 06: fact_fee_payment (Grain: 1 row per fee challan)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_fee_payment (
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
JOIN LATERAL (
    SELECT s.student_key
    FROM dw.dim_student s
    WHERE s.student_id = fc.student_id
      AND s.effective_from <= fc.due_date
      AND (s.effective_to IS NULL OR s.effective_to >= fc.due_date)
    ORDER BY s.effective_from DESC, s.student_key DESC
    LIMIT 1
) s ON TRUE
JOIN dw.dim_university u         ON u.uni_code = fc.uni_code
JOIN dw.dim_fee_type ft          ON ft.fee_type_id = fc.fee_type_id
ON CONFLICT (challan_no) DO UPDATE
SET payment_id = EXCLUDED.payment_id,
    student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    fee_type_key = EXCLUDED.fee_type_key,
    due_date_key = EXCLUDED.due_date_key,
    payment_date_key = EXCLUDED.payment_date_key,
    semester_code = EXCLUDED.semester_code,
    bank_name = EXCLUDED.bank_name,
    is_paid = EXCLUDED.is_paid,
    amount_due_pkr = EXCLUDED.amount_due_pkr,
    amount_paid_pkr = EXCLUDED.amount_paid_pkr,
    outstanding_pkr = EXCLUDED.outstanding_pkr
WHERE ROW(dw.fact_fee_payment.payment_id, dw.fact_fee_payment.student_key,
          dw.fact_fee_payment.university_key, dw.fact_fee_payment.fee_type_key,
          dw.fact_fee_payment.due_date_key, dw.fact_fee_payment.payment_date_key,
          dw.fact_fee_payment.semester_code, dw.fact_fee_payment.bank_name,
          dw.fact_fee_payment.is_paid, dw.fact_fee_payment.amount_due_pkr,
          dw.fact_fee_payment.amount_paid_pkr, dw.fact_fee_payment.outstanding_pkr)
      IS DISTINCT FROM
      ROW(EXCLUDED.payment_id, EXCLUDED.student_key, EXCLUDED.university_key,
          EXCLUDED.fee_type_key, EXCLUDED.due_date_key, EXCLUDED.payment_date_key,
          EXCLUDED.semester_code, EXCLUDED.bank_name, EXCLUDED.is_paid,
          EXCLUDED.amount_due_pkr, EXCLUDED.amount_paid_pkr, EXCLUDED.outstanding_pkr);

CREATE INDEX IF NOT EXISTS ix_fact_fee_stu ON dw.fact_fee_payment(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_uni ON dw.fact_fee_payment(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_ft  ON dw.fact_fee_payment(fee_type_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_due_date ON dw.fact_fee_payment(due_date_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_paid_date ON dw.fact_fee_payment(payment_date_key);

-- -----------------------------------------------------------------------------
-- 7. Team 07: fact_scholarship_award (Grain: 1 row per scholarship award)
--    award_status stored as degenerate dimension (no extra dim_award_status).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_scholarship_award (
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
JOIN LATERAL (
    SELECT s.student_key
    FROM dw.dim_student s
    WHERE s.student_id = sa.student_id
      AND s.effective_from <= sa.award_date
      AND (s.effective_to IS NULL OR s.effective_to >= sa.award_date)
    ORDER BY s.effective_from DESC, s.student_key DESC
    LIMIT 1
) s ON TRUE
JOIN dw.dim_university u   ON u.uni_code = sa.uni_code
JOIN LATERAL (
    SELECT sp.scholarship_key, sp.max_amount_pkr
    FROM dw.dim_scholarship sp
    WHERE sp.scholarship_id = sa.scholarship_id
      AND sp.effective_from <= sa.award_date
      AND (sp.effective_to IS NULL OR sp.effective_to >= sa.award_date)
    ORDER BY sp.effective_from DESC, sp.scholarship_key DESC
    LIMIT 1
) sp ON TRUE
ON CONFLICT (award_id) DO UPDATE
SET student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    scholarship_key = EXCLUDED.scholarship_key,
    award_date_key = EXCLUDED.award_date_key,
    award_status = EXCLUDED.award_status,
    is_final_decision = EXCLUDED.is_final_decision,
    amount_awarded_pkr = EXCLUDED.amount_awarded_pkr,
    exceeds_program_max = EXCLUDED.exceeds_program_max
WHERE ROW(dw.fact_scholarship_award.student_key,
          dw.fact_scholarship_award.university_key,
          dw.fact_scholarship_award.scholarship_key,
          dw.fact_scholarship_award.award_date_key,
          dw.fact_scholarship_award.award_status,
          dw.fact_scholarship_award.is_final_decision,
          dw.fact_scholarship_award.amount_awarded_pkr,
          dw.fact_scholarship_award.exceeds_program_max)
      IS DISTINCT FROM
      ROW(EXCLUDED.student_key, EXCLUDED.university_key, EXCLUDED.scholarship_key,
          EXCLUDED.award_date_key, EXCLUDED.award_status, EXCLUDED.is_final_decision,
          EXCLUDED.amount_awarded_pkr, EXCLUDED.exceeds_program_max);

CREATE INDEX IF NOT EXISTS ix_fact_sch_stu ON dw.fact_scholarship_award(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_uni ON dw.fact_scholarship_award(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_prg ON dw.fact_scholarship_award(scholarship_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_dt  ON dw.fact_scholarship_award(award_date_key);

-- -----------------------------------------------------------------------------
-- 8. Team 08: fact_publication & bridge_paper_author
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_publication (
    publication_key             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    paper_id                    VARCHAR(25)  NOT NULL UNIQUE,
    university_key              INT          NOT NULL REFERENCES dw.dim_university(university_key),
    journal_key                 INT          NOT NULL REFERENCES dw.dim_journal(journal_key),
    publication_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    paper_title                 TEXT         NOT NULL,
    citations_count             INT          NOT NULL CHECK (citations_count >= 0),
    impact_factor               NUMERIC(6,3),
    missing_impact_factor_flag  BOOLEAN      NOT NULL,
    author_count                SMALLINT     NOT NULL CHECK (author_count > 0)
);

INSERT INTO dw.fact_publication (
    paper_id, university_key, journal_key, publication_date_key,
    paper_title, citations_count, impact_factor, missing_impact_factor_flag, author_count
)
SELECT
    pub.paper_id,
    u.university_key,
    j.journal_key,
    clean.to_date_key(pub.publication_date),
    pub.paper_title,
    pub.citations_count,
    pub.impact_factor,
    pub.missing_impact_factor_flag,
    pub.author_count
FROM clean.publications pub
JOIN dw.dim_university u ON u.uni_code = pub.uni_code
JOIN LATERAL (
    SELECT j.journal_key
    FROM dw.dim_journal j
    WHERE j.journal_id = pub.journal_id
      AND j.effective_from <= pub.publication_date
      AND (j.effective_to IS NULL OR j.effective_to >= pub.publication_date)
    ORDER BY j.effective_from DESC, j.journal_key DESC
    LIMIT 1
) j ON TRUE
ON CONFLICT (paper_id) DO UPDATE
SET university_key = EXCLUDED.university_key,
    journal_key = EXCLUDED.journal_key,
    publication_date_key = EXCLUDED.publication_date_key,
    paper_title = EXCLUDED.paper_title,
    citations_count = EXCLUDED.citations_count,
    impact_factor = EXCLUDED.impact_factor,
    missing_impact_factor_flag = EXCLUDED.missing_impact_factor_flag,
    author_count = EXCLUDED.author_count
WHERE ROW(dw.fact_publication.university_key, dw.fact_publication.journal_key,
          dw.fact_publication.publication_date_key, dw.fact_publication.paper_title,
          dw.fact_publication.citations_count, dw.fact_publication.impact_factor,
          dw.fact_publication.missing_impact_factor_flag, dw.fact_publication.author_count)
      IS DISTINCT FROM
      ROW(EXCLUDED.university_key, EXCLUDED.journal_key, EXCLUDED.publication_date_key,
          EXCLUDED.paper_title, EXCLUDED.citations_count, EXCLUDED.impact_factor,
          EXCLUDED.missing_impact_factor_flag, EXCLUDED.author_count);

CREATE INDEX IF NOT EXISTS ix_fact_pub_uni ON dw.fact_publication(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_pub_jrn ON dw.fact_publication(journal_key);
CREATE INDEX IF NOT EXISTS ix_fact_pub_date ON dw.fact_publication(publication_date_key);

-- 1 Bridge Table: M:N publications <-> faculty
CREATE TABLE IF NOT EXISTS dw.bridge_paper_author (
    publication_key  BIGINT   NOT NULL REFERENCES dw.fact_publication(publication_key),
    faculty_key      INT      NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    author_order     SMALLINT NOT NULL CHECK (author_order > 0),
    PRIMARY KEY (publication_key, faculty_key)
);
CREATE INDEX IF NOT EXISTS ix_bridge_paper_author_faculty
    ON dw.bridge_paper_author(faculty_key);

INSERT INTO dw.bridge_paper_author (publication_key, faculty_key, author_order)
SELECT
    fp.publication_key,
    f.faculty_key,
    pa.author_order
FROM clean.paper_authors pa
JOIN dw.fact_publication fp ON fp.paper_id = pa.paper_id
JOIN dw.dim_date pub_date ON pub_date.date_key = fp.publication_date_key
JOIN LATERAL (
    SELECT f.faculty_key
    FROM dw.dim_faculty f
    WHERE f.faculty_id = pa.faculty_id
      AND f.effective_from <= pub_date.full_date
      AND (f.effective_to IS NULL OR f.effective_to >= pub_date.full_date)
    ORDER BY f.effective_from DESC, f.faculty_key DESC
    LIMIT 1
) f ON TRUE
ON CONFLICT (publication_key, faculty_key) DO UPDATE
SET author_order = EXCLUDED.author_order
WHERE dw.bridge_paper_author.author_order IS DISTINCT FROM EXCLUDED.author_order;

-- -----------------------------------------------------------------------------
-- 9. Team 09: fact_facility_snapshot (hostel detail remains in clean)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_facility_snapshot (
    snapshot_key       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    snapshot_id        VARCHAR(25) NOT NULL UNIQUE,
    university_key     INT         NOT NULL REFERENCES dw.dim_university(university_key),
    facility_type_key  SMALLINT    NOT NULL REFERENCES dw.dim_facility_type(facility_type_key),
    snapshot_year      SMALLINT    NOT NULL,
    units_available    INT         NOT NULL CHECK (units_available >= 0),
    capacity           INT         NOT NULL CHECK (capacity >= 0),
    occupied           INT         NOT NULL CHECK (occupied >= 0),
    CONSTRAINT uq_facility_snapshot UNIQUE (university_key, facility_type_key, snapshot_year)
);

INSERT INTO dw.fact_facility_snapshot (
    snapshot_id, university_key, facility_type_key, snapshot_year,
    units_available, capacity, occupied
)
SELECT
    f.snapshot_id,
    u.university_key,
    ft.facility_type_key,
    f.year,
    f.units_available,
    f.capacity,
    f.occupied
FROM clean.facilities f
JOIN dw.dim_university u     ON u.uni_code = f.uni_code
JOIN dw.dim_facility_type ft ON ft.facility_type_id = f.facility_type_id
ON CONFLICT (university_key, facility_type_key, snapshot_year) DO UPDATE
SET snapshot_id = EXCLUDED.snapshot_id,
    units_available = EXCLUDED.units_available,
    capacity = EXCLUDED.capacity,
    occupied = EXCLUDED.occupied
WHERE ROW(dw.fact_facility_snapshot.snapshot_id,
          dw.fact_facility_snapshot.units_available,
          dw.fact_facility_snapshot.capacity,
          dw.fact_facility_snapshot.occupied)
      IS DISTINCT FROM
      ROW(EXCLUDED.snapshot_id, EXCLUDED.units_available,
          EXCLUDED.capacity, EXCLUDED.occupied);

-- -----------------------------------------------------------------------------
-- 10. Team 10: fact_alumni_placement (Grain: 1 row per graduate survey response)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_alumni_placement (
    placement_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    placement_id       VARCHAR(25)   NOT NULL UNIQUE,
    student_key        INT           NOT NULL REFERENCES dw.dim_student(student_key),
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
ALTER TABLE dw.fact_alumni_placement
    DROP CONSTRAINT IF EXISTS fact_alumni_placement_student_key_key;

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
JOIN LATERAL (
    SELECT s.student_key
    FROM dw.dim_student s
    WHERE s.student_id = es.student_id
      AND s.effective_from <= es.job_start_date
      AND (s.effective_to IS NULL OR s.effective_to >= es.job_start_date)
    ORDER BY s.effective_from DESC, s.student_key DESC
    LIMIT 1
) s ON TRUE
JOIN dw.dim_university u ON u.uni_code = es.uni_code
JOIN LATERAL (
    SELECT e.employer_key
    FROM dw.dim_employer e
    WHERE e.employer_id = es.employer_id
      AND e.effective_from <= es.job_start_date
      AND (e.effective_to IS NULL OR e.effective_to >= es.job_start_date)
    ORDER BY e.effective_from DESC, e.employer_key DESC
    LIMIT 1
) e ON TRUE
ON CONFLICT (placement_id) DO UPDATE
SET placement_id = EXCLUDED.placement_id,
    university_key = EXCLUDED.university_key,
    employer_key = EXCLUDED.employer_key,
    job_start_date_key = EXCLUDED.job_start_date_key,
    graduation_year = EXCLUDED.graduation_year,
    final_cgpa = EXCLUDED.final_cgpa,
    employment_status = EXCLUDED.employment_status,
    is_employed = EXCLUDED.is_employed,
    start_salary_pkr = EXCLUDED.start_salary_pkr,
    months_to_job = EXCLUDED.months_to_job
WHERE ROW(dw.fact_alumni_placement.student_key,
          dw.fact_alumni_placement.university_key,
          dw.fact_alumni_placement.employer_key,
          dw.fact_alumni_placement.job_start_date_key,
          dw.fact_alumni_placement.graduation_year,
          dw.fact_alumni_placement.final_cgpa,
          dw.fact_alumni_placement.employment_status,
          dw.fact_alumni_placement.is_employed,
          dw.fact_alumni_placement.start_salary_pkr,
          dw.fact_alumni_placement.months_to_job)
      IS DISTINCT FROM
      ROW(EXCLUDED.student_key, EXCLUDED.university_key, EXCLUDED.employer_key,
          EXCLUDED.job_start_date_key, EXCLUDED.graduation_year, EXCLUDED.final_cgpa,
          EXCLUDED.employment_status, EXCLUDED.is_employed,
          EXCLUDED.start_salary_pkr, EXCLUDED.months_to_job);

CREATE INDEX IF NOT EXISTS ix_fact_alum_uni ON dw.fact_alumni_placement(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_alum_emp ON dw.fact_alumni_placement(employer_key);
CREATE INDEX IF NOT EXISTS ix_fact_alum_student ON dw.fact_alumni_placement(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_alum_date ON dw.fact_alumni_placement(job_start_date_key);
