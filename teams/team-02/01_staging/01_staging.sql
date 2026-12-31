-- Team 02: Academic Programs — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 02: Academic Programs
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_programs CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_programs (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    program_code        TEXT,
    program_name        TEXT,
    department          TEXT,
    school_name         TEXT,
    degree_level        TEXT,
    duration_years      TEXT,
    total_credit_hours  TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_university_programs CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_university_programs (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    program_code     TEXT,
    year             TEXT,
    seats            TEXT,
    enrolled_count   TEXT,
    courses_offered  TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

