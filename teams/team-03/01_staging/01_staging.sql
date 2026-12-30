-- Team 03: Faculty Directory — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 03: Faculty Directory
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_faculty CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_faculty (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    faculty_id      TEXT,
    name            TEXT,
    gender          TEXT,
    highest_degree  TEXT,
    designation     TEXT,
    department      TEXT,
    joining_date    TEXT,
    current_salary  TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_faculty_yearly CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_faculty_yearly (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    faculty_year_id   TEXT,
    faculty_id        TEXT,
    year              TEXT,
    salary_pkr        TEXT,
    courses_taught    TEXT,
    years_experience  TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

