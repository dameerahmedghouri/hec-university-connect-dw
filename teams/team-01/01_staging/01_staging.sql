-- Team 01: Students & Admissions — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 01: Students & Admissions
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_applicants CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_applicants (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    applicant_id      TEXT,
    name              TEXT,
    gender            TEXT,
    dob               TEXT,
    home_city         TEXT,
    home_province     TEXT,
    home_area_type    TEXT,
    program_code      TEXT,
    entry_test_marks  TEXT,
    admission_date    TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_admission_status CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_admission_status (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    applicant_id  TEXT,
    status        TEXT,
    merit_no      TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

