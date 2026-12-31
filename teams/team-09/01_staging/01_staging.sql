-- Team 09: Campus & Hostels — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 09: Campus & Hostels
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_facility_types CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_facility_types (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    facility_type_id    TEXT,
    facility_type_name  TEXT,
    facility_group      TEXT,
    unit_name           TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_facilities CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_facilities (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    snapshot_id       TEXT,
    facility_type_id  TEXT,
    year              TEXT,
    units_available   TEXT,
    capacity          TEXT,
    occupied          TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_hostel_occupancy CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_hostel_occupancy (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    year             TEXT,
    hostel_name      TEXT,
    rooms            TEXT,
    capacity         TEXT,
    students_living  TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

