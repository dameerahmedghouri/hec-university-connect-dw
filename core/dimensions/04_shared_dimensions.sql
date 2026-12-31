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
-- Type 2 history uses inclusive DATE ranges. Existing rows are baseline snapshots
-- because the current feeds do not supply general valid-from timestamps.
-- =============================================================================

CREATE TEMP TABLE IF NOT EXISTS scd_run_before (
    dimension_name TEXT NOT NULL,
    natural_key TEXT NOT NULL,
    surrogate_key TEXT NOT NULL,
    was_current BOOLEAN NOT NULL,
    attributes JSONB NOT NULL,
    PRIMARY KEY (dimension_name, surrogate_key)
) ON COMMIT PRESERVE ROWS;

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

INSERT INTO scd_run_before
SELECT 'dim_university', d.uni_code, d.university_key::text, TRUE,
       to_jsonb(d)
FROM dw.dim_university d
ON CONFLICT DO NOTHING;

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
    province = coalesce(EXCLUDED.province, dw.dim_university.province)
WHERE ROW(
    dw.dim_university.university_name,
    dw.dim_university.city,
    dw.dim_university.province
) IS DISTINCT FROM ROW(
    CASE
        WHEN EXCLUDED.university_name <> EXCLUDED.uni_code
        THEN EXCLUDED.university_name
        ELSE dw.dim_university.university_name
    END,
    coalesce(EXCLUDED.city, dw.dim_university.city),
    coalesce(EXCLUDED.province, dw.dim_university.province)
);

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
    program_code        VARCHAR(15)  NOT NULL,
    program_name        VARCHAR(120) NOT NULL,
    department          VARCHAR(120) NOT NULL,
    school_name         VARCHAR(120) NOT NULL,
    degree_level        VARCHAR(10)  NOT NULL,
    duration_years      SMALLINT     NOT NULL CHECK (duration_years > 0),
    total_credit_hours  SMALLINT     NOT NULL CHECK (total_credit_hours > 0),
    effective_from      DATE         NOT NULL DEFAULT DATE '1900-01-01',
    effective_to        DATE,
    is_current          BOOLEAN      NOT NULL DEFAULT TRUE,
    record_hash         TEXT,
    previous_department VARCHAR(120)
);

ALTER TABLE dw.dim_program
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT,
    ADD COLUMN IF NOT EXISTS previous_department VARCHAR(120);
ALTER TABLE dw.dim_program
    ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_program
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_program
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_program'::regclass
          AND conname = 'ck_dim_program_effective_range'
    ) THEN
        ALTER TABLE dw.dim_program
            ADD CONSTRAINT ck_dim_program_effective_range
                CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_program DROP CONSTRAINT IF EXISTS dim_program_program_code_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_program_current
    ON dw.dim_program (program_code) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_program_nk_effective
    ON dw.dim_program (program_code, effective_from, effective_to);
INSERT INTO scd_run_before
SELECT 'dim_program', d.program_code, d.program_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current',
                           'record_hash','previous_department']
FROM dw.dim_program d
ON CONFLICT DO NOTHING;

UPDATE dw.dim_program d
SET effective_to = CURRENT_DATE - 1,
    is_current = FALSE
FROM clean.programs s
WHERE d.program_code = s.program_code
  AND d.is_current
  AND ROW(d.program_name, d.department, d.school_name, d.degree_level,
          d.duration_years, d.total_credit_hours)
      IS DISTINCT FROM
      ROW(s.program_name, s.department, s.school_name, s.degree_level,
          s.duration_years, s.total_credit_hours);

INSERT INTO dw.dim_program (
    program_code, program_name, department, school_name, degree_level,
    duration_years, total_credit_hours, effective_from, is_current,
    record_hash, previous_department
)
SELECT s.program_code, s.program_name, s.department, s.school_name,
       s.degree_level, s.duration_years, s.total_credit_hours,
       CASE WHEN prior.program_key IS NULL THEN DATE '1900-01-01' ELSE CURRENT_DATE END,
       TRUE,
       md5(jsonb_build_array(s.program_name, s.department, s.school_name,
           s.degree_level, s.duration_years, s.total_credit_hours)::text),
       prior.department
FROM clean.programs s
LEFT JOIN LATERAL (
    SELECT d.program_key, d.department
    FROM dw.dim_program d
    WHERE d.program_code = s.program_code
    ORDER BY d.effective_from DESC, d.program_key DESC
    LIMIT 1
) prior ON TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_program d
    WHERE d.program_code = s.program_code AND d.is_current
);

UPDATE dw.dim_program d
SET record_hash = md5(jsonb_build_array(d.program_name, d.department,
    d.school_name, d.degree_level, d.duration_years, d.total_credit_hours)::text)
WHERE d.is_current
  AND d.record_hash IS DISTINCT FROM md5(jsonb_build_array(d.program_name,
      d.department, d.school_name, d.degree_level, d.duration_years,
      d.total_credit_hours)::text);

-- -----------------------------------------------------------------------------
-- 4. dw.dim_faculty (150 unique faculty members)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_faculty (
    faculty_key               INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faculty_id                VARCHAR(20)   NOT NULL,
    university_key            INT           NOT NULL REFERENCES dw.dim_university(university_key),
    full_name                 VARCHAR(120)  NOT NULL,
    gender                    VARCHAR(15)   NOT NULL,
    highest_degree            VARCHAR(20)   NOT NULL,
    designation               VARCHAR(60)   NOT NULL,
    missing_designation_flag  BOOLEAN       NOT NULL,
    department                VARCHAR(120)  NOT NULL,
    joining_date_key          INT           NOT NULL REFERENCES dw.dim_date(date_key),
    current_salary_pkr        NUMERIC(12,2) NOT NULL CHECK (current_salary_pkr >= 0),
    effective_from            DATE          NOT NULL DEFAULT DATE '1900-01-01',
    effective_to              DATE,
    is_current                BOOLEAN       NOT NULL DEFAULT TRUE,
    record_hash               TEXT,
    previous_designation      VARCHAR(60)
);

ALTER TABLE dw.dim_faculty
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT,
    ADD COLUMN IF NOT EXISTS previous_designation VARCHAR(60);
ALTER TABLE dw.dim_faculty
    ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_faculty
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_faculty
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_faculty'::regclass
          AND conname = 'ck_dim_faculty_effective_range'
    ) THEN
        ALTER TABLE dw.dim_faculty
            ADD CONSTRAINT ck_dim_faculty_effective_range
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_faculty DROP CONSTRAINT IF EXISTS dim_faculty_faculty_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_faculty_current
    ON dw.dim_faculty (faculty_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_faculty_nk_effective
    ON dw.dim_faculty (faculty_id, effective_from, effective_to);
CREATE INDEX IF NOT EXISTS ix_dim_faculty_university
    ON dw.dim_faculty (university_key);
INSERT INTO scd_run_before
SELECT 'dim_faculty', d.faculty_id, d.faculty_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current',
                           'record_hash','previous_designation']
FROM dw.dim_faculty d
ON CONFLICT DO NOTHING;

UPDATE dw.dim_faculty d
SET full_name = s.full_name,
    gender = s.gender,
    missing_designation_flag = s.missing_designation_flag,
    joining_date_key = clean.to_date_key(s.joining_date),
    current_salary_pkr = s.current_salary_pkr
FROM clean.faculty s
WHERE d.faculty_id = s.faculty_id
  AND ROW(d.full_name, d.gender, d.missing_designation_flag,
          d.joining_date_key, d.current_salary_pkr)
      IS DISTINCT FROM
      ROW(s.full_name, s.gender, s.missing_designation_flag,
          clean.to_date_key(s.joining_date), s.current_salary_pkr);

UPDATE dw.dim_faculty d
SET effective_to = CURRENT_DATE - 1,
    is_current = FALSE
FROM clean.faculty s
WHERE d.faculty_id = s.faculty_id
  AND d.is_current
  AND ROW(d.highest_degree, d.designation, d.department)
      IS DISTINCT FROM
      ROW(s.highest_degree, s.designation, s.department);

INSERT INTO dw.dim_faculty (
    faculty_id, university_key, full_name, gender, highest_degree,
    designation, missing_designation_flag, department, joining_date_key,
    current_salary_pkr, effective_from, is_current, record_hash,
    previous_designation
)
SELECT s.faculty_id, u.university_key, s.full_name, s.gender,
       s.highest_degree, s.designation, s.missing_designation_flag,
       s.department, clean.to_date_key(s.joining_date), s.current_salary_pkr,
       CASE WHEN prior.faculty_key IS NULL THEN DATE '1900-01-01' ELSE CURRENT_DATE END,
       TRUE,
       md5(jsonb_build_array(s.highest_degree, s.designation, s.department)::text),
       prior.designation
FROM clean.faculty s
JOIN dw.dim_university u ON u.uni_code = s.uni_code
LEFT JOIN LATERAL (
    SELECT d.faculty_key, d.designation
    FROM dw.dim_faculty d
    WHERE d.faculty_id = s.faculty_id
    ORDER BY d.effective_from DESC, d.faculty_key DESC
    LIMIT 1
) prior ON TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_faculty d
    WHERE d.faculty_id = s.faculty_id AND d.is_current
);

UPDATE dw.dim_faculty d
SET record_hash = md5(jsonb_build_array(d.highest_degree, d.designation, d.department)::text)
WHERE d.is_current
  AND d.record_hash IS DISTINCT FROM
      md5(jsonb_build_array(d.highest_degree, d.designation, d.department)::text);

-- -----------------------------------------------------------------------------
-- 5. dw.dim_student (2,000 unique operational students across all student facts)
--    NOTE: Source applicants.csv uses APP-UNI-NNNNN with no foreign key link
--    to operational UNI-YY-NNNNN IDs, so applicant demographics live directly
--    on dw.fact_admission (zero fabricated mappings, zero orphan FKs).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.dim_student (
    student_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id       VARCHAR(25)  NOT NULL,
    university_key   INT          NOT NULL REFERENCES dw.dim_university(university_key),
    admission_year   SMALLINT     NOT NULL CHECK (admission_year BETWEEN 2000 AND 2100),
    is_graduate      BOOLEAN      NOT NULL DEFAULT FALSE,
    graduation_year  SMALLINT,
    final_cgpa       NUMERIC(4,2) CHECK (final_cgpa IS NULL OR (final_cgpa BETWEEN 0 AND 4)),
    effective_from   DATE         NOT NULL DEFAULT DATE '1900-01-01',
    effective_to     DATE,
    is_current       BOOLEAN      NOT NULL DEFAULT TRUE,
    record_hash      TEXT
);

ALTER TABLE dw.dim_student
    ADD COLUMN IF NOT EXISTS effective_from DATE,
    ADD COLUMN IF NOT EXISTS effective_to DATE,
    ADD COLUMN IF NOT EXISTS is_current BOOLEAN,
    ADD COLUMN IF NOT EXISTS record_hash TEXT;
ALTER TABLE dw.dim_student
    ALTER COLUMN effective_from SET DEFAULT DATE '1900-01-01';
UPDATE dw.dim_student
SET effective_from = COALESCE(effective_from, DATE '1900-01-01'),
    is_current = COALESCE(is_current, TRUE);
ALTER TABLE dw.dim_student
    ALTER COLUMN effective_from SET NOT NULL,
    ALTER COLUMN is_current SET DEFAULT TRUE,
    ALTER COLUMN is_current SET NOT NULL;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'dw.dim_student'::regclass
          AND conname = 'ck_dim_student_effective_range'
    ) THEN
        ALTER TABLE dw.dim_student
            ADD CONSTRAINT ck_dim_student_effective_range
            CHECK (effective_to IS NULL OR effective_to >= effective_from);
    END IF;
END;
$$;
ALTER TABLE dw.dim_student DROP CONSTRAINT IF EXISTS dim_student_student_id_key;
CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_student_current
    ON dw.dim_student (student_id) WHERE is_current;
CREATE INDEX IF NOT EXISTS ix_dim_student_nk_effective
    ON dw.dim_student (student_id, effective_from, effective_to);
CREATE INDEX IF NOT EXISTS ix_dim_student_university
    ON dw.dim_student (university_key);
INSERT INTO scd_run_before
SELECT 'dim_student', d.student_id, d.student_key::text, d.is_current,
       to_jsonb(d) - ARRAY['effective_from','effective_to','is_current','record_hash']
FROM dw.dim_student d
ON CONFLICT DO NOTHING;

CREATE TEMP TABLE IF NOT EXISTS scd_student_source (
    student_id VARCHAR(25) PRIMARY KEY,
    university_key INT NOT NULL,
    admission_year SMALLINT NOT NULL,
    is_graduate BOOLEAN NOT NULL,
    graduation_year SMALLINT,
    final_cgpa NUMERIC(4,2)
) ON COMMIT PRESERVE ROWS;
TRUNCATE scd_student_source;
INSERT INTO scd_student_source
WITH all_students AS (
    SELECT DISTINCT student_id FROM clean.enrollments
    UNION SELECT DISTINCT student_id FROM clean.exam_marks
    UNION SELECT DISTINCT student_id FROM clean.fee_challans
    UNION SELECT DISTINCT student_id FROM clean.scholarship_awards
    UNION SELECT DISTINCT student_id FROM clean.graduates
    UNION SELECT DISTINCT student_id FROM clean.employment_survey
)
SELECT s.student_id, u.university_key,
       (2000 + split_part(s.student_id, '-', 2)::int)::smallint,
       (g.student_id IS NOT NULL), g.graduation_year, g.final_cgpa
FROM all_students s
JOIN dw.dim_university u ON u.uni_code = split_part(s.student_id, '-', 1)
LEFT JOIN clean.graduates g ON g.student_id = s.student_id
ORDER BY s.student_id;

UPDATE dw.dim_student d
SET university_key = s.university_key,
    admission_year = s.admission_year
FROM scd_student_source s
WHERE d.student_id = s.student_id
  AND ROW(d.university_key, d.admission_year)
      IS DISTINCT FROM ROW(s.university_key, s.admission_year);

UPDATE dw.dim_student d
SET effective_to = CASE
        WHEN NOT d.is_graduate AND s.is_graduate AND s.graduation_year IS NOT NULL
            THEN make_date(s.graduation_year, 12, 31) - 1
        ELSE CURRENT_DATE - 1
    END,
    is_current = FALSE
FROM scd_student_source s
WHERE d.student_id = s.student_id
  AND d.is_current
  AND ROW(d.is_graduate, d.graduation_year, d.final_cgpa)
      IS DISTINCT FROM ROW(s.is_graduate, s.graduation_year, s.final_cgpa);

INSERT INTO dw.dim_student (
    student_id, university_key, admission_year, is_graduate, graduation_year,
    final_cgpa, effective_from, is_current, record_hash
)
SELECT s.student_id, s.university_key, s.admission_year, s.is_graduate,
       s.graduation_year, s.final_cgpa,
       CASE
           WHEN prior.student_key IS NULL THEN DATE '1900-01-01'
           WHEN NOT prior.is_graduate AND s.is_graduate AND s.graduation_year IS NOT NULL
               THEN make_date(s.graduation_year, 12, 31)
           ELSE CURRENT_DATE
       END,
       TRUE,
       md5(jsonb_build_array(s.is_graduate, s.graduation_year, s.final_cgpa)::text)
FROM scd_student_source s
LEFT JOIN LATERAL (
    SELECT d.student_key, d.is_graduate
    FROM dw.dim_student d
    WHERE d.student_id = s.student_id
    ORDER BY d.effective_from DESC, d.student_key DESC
    LIMIT 1
) prior ON TRUE
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_student d
    WHERE d.student_id = s.student_id AND d.is_current
);

UPDATE dw.dim_student d
SET record_hash = md5(jsonb_build_array(d.is_graduate, d.graduation_year, d.final_cgpa)::text)
WHERE d.is_current
  AND d.record_hash IS DISTINCT FROM
      md5(jsonb_build_array(d.is_graduate, d.graduation_year, d.final_cgpa)::text);
