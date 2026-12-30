-- Team 08: Research & Publications — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 08: Research & Publications
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_journals CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_journals (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    journal_id    TEXT,
    journal_name  TEXT,
    publisher     TEXT,
    country       TEXT,
    quartile      TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_publications CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_publications (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    paper_id          TEXT,
    journal_id        TEXT,
    publication_date  TEXT,
    paper_title       TEXT,
    citations         TEXT,
    impact_factor     TEXT,
    author_count      TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_paper_authors CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_paper_authors (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    paper_id      TEXT,
    faculty_id    TEXT,
    author_order  TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

