-- Team 04: Course Enrolment — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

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
