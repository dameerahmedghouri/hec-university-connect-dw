-- Team 05: Exams & Grades — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 05: Exams & Grades
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_exam_marks CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_exam_marks (
    uni_code     TEXT NOT NULL,
    source_file  TEXT NOT NULL,
    result_id    TEXT,
    student_id   TEXT,
    course_code  TEXT,
    semester     TEXT,
    exam_date    TEXT,
    midterm      TEXT,
    final        TEXT,
    assignment   TEXT,
    loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_grade_scale CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_grade_scale (
    uni_code       TEXT NOT NULL,
    source_file    TEXT NOT NULL,
    grade_code     TEXT,
    min_marks      TEXT,
    max_marks      TEXT,
    grade_points   TEXT,
    result_status  TEXT,
    loaded_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

