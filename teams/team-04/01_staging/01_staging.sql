-- Team 04: Course Enrolment — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 04: Course Enrolment
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_course_sections CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_course_sections (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    section_id      TEXT,
    course_code     TEXT,
    course_name     TEXT,
    program_code    TEXT,
    credit_hours    TEXT,
    course_type     TEXT,
    semester_level  TEXT,
    faculty_id      TEXT,
    semester        TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_enrollments CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_enrollments (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    enrollment_id       TEXT,
    student_id          TEXT,
    section_id          TEXT,
    attendance_percent  TEXT,
    enroll_date         TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

