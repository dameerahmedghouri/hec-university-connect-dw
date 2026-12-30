-- 01_STAGING.SQL
-- Run in pgAdmin Query Tool. Import CSVs into the staging tables using pgAdmin
-- right-click table > Import/Export Data > Import, Header=Yes, Format=CSV.
-- Keep staging columns as TEXT so dirty values do not break the import.

CREATE SCHEMA IF NOT EXISTS fee_dw;

DROP TABLE IF EXISTS fee_dw.stg_fee_types;
CREATE TABLE fee_dw.stg_fee_types (
    fee_type_id          TEXT,
    fee_type_name        TEXT,
    fee_category         TEXT,
    is_refundable_flag   TEXT,
    source_file          TEXT DEFAULT 'fee_types.csv',
    loaded_at            TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DROP TABLE IF EXISTS fee_dw.stg_fee_challans;
CREATE TABLE fee_dw.stg_fee_challans (
    challan_no    TEXT,
    student_id    TEXT,
    fee_type_id   TEXT,
    amount_due    TEXT,
    due_date      TEXT,
    semester      TEXT,
    source_file   TEXT DEFAULT 'fee_challans.csv',
    loaded_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Import each CSV into its matching staging table.
-- For additional files with the SAME columns, append rows to the same table.
-- If the CSV does not contain source_file, leave it out of the import mapping;
-- the default will identify it as the default source. You can update it after import:
-- UPDATE fee_dw.stg_fee_challans SET source_file='another_challan_file.csv'
-- WHERE source_file='fee_challans.csv' AND loaded_at::date=CURRENT_DATE;

-- Quick staging checks
SELECT 'stg_fee_types' AS table_name, COUNT(*) AS row_count
FROM fee_dw.stg_fee_types
UNION ALL
SELECT 'stg_fee_challans', COUNT(*) FROM fee_dw.stg_fee_challans;

SELECT * FROM fee_dw.stg_fee_types LIMIT 20;
SELECT * FROM fee_dw.stg_fee_challans LIMIT 20;
