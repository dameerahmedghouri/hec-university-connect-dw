-- Team 07: Scholarships — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 07: Scholarships
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_scholarship_programs CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_scholarship_programs (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    scholarship_id    TEXT,
    scholarship_name  TEXT,
    scholarship_type  TEXT,
    funder            TEXT,
    max_amount_pkr    TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_scholarship_awards CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_scholarship_awards (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    award_id        TEXT,
    student_id      TEXT,
    scholarship_id  TEXT,
    amount_awarded  TEXT,
    award_date      TEXT,
    status          TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

