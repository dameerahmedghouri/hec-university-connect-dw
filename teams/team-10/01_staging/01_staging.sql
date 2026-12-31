-- Team 10: Alumni & Employment — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 10: Alumni & Employment
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_employers CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_employers (
    uni_code       TEXT NOT NULL,
    source_file    TEXT NOT NULL,
    employer_id    TEXT,
    employer_name  TEXT,
    industry       TEXT,
    city           TEXT,
    employer_size  TEXT,
    loaded_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_graduates CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_graduates (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    student_id       TEXT,
    graduation_year  TEXT,
    final_cgpa       TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_employment_survey CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_employment_survey (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    placement_id    TEXT,
    student_id      TEXT,
    employer_id     TEXT,
    job_start_date  TEXT,
    start_salary    TEXT,
    months_to_job   TEXT,
    status          TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
