-- Team 06: Tuition Fees — Canonical PostgreSQL Staging DDL
-- Source CSVs are discovered under the configured raw-data roots.
CREATE SCHEMA IF NOT EXISTS staging;

-- Team 06: Tuition Fees
-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_fee_types CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_fee_types (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    fee_type_id         TEXT,
    fee_type_name       TEXT,
    fee_category        TEXT,
    is_refundable_flag  TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_fee_challans CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_fee_challans (
    uni_code     TEXT NOT NULL,
    source_file  TEXT NOT NULL,
    challan_no   TEXT,
    student_id   TEXT,
    fee_type_id  TEXT,
    amount_due   TEXT,
    due_date     TEXT,
    semester     TEXT,
    loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Managed by core/integration/01_create_schemas_and_staging.sql: staging.stg_bank_payments CASCADE;
CREATE TABLE IF NOT EXISTS staging.stg_bank_payments (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    payment_id    TEXT,
    challan_no    TEXT,
    amount_paid   TEXT,
    payment_date  TEXT,
    bank          TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

