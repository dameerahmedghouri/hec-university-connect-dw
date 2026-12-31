-- Team 01: Students & Admissions — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 1. Team 01: Applicants & Admission Status
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.applicants CASCADE;
CREATE TABLE clean.applicants AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                                      AS uni_code,
        source_file,
        upper(btrim(applicant_id))                                  AS applicant_id,
        initcap(regexp_replace(btrim(name), '\s+', ' ', 'g'))       AS full_name,
        clean.normalize_gender(gender)                              AS gender,
        clean.safe_parse_date(dob)                                  AS dob,
        clean.normalize_city(home_city)                             AS home_city,
        regexp_replace(btrim(home_province), '\s+', ' ', 'g')       AS home_province,
        initcap(lower(btrim(home_area_type)))                       AS home_area_type,
        upper(btrim(program_code))                                  AS program_code,
        clean.safe_parse_numeric(entry_test_marks)                  AS entry_test_marks,
        clean.safe_parse_date(admission_date)                       AS admission_date,
        row_number() OVER (
            PARTITION BY upper(btrim(applicant_id))
            ORDER BY source_file, ctid
        )                                                           AS rn,
        to_jsonb(s)                                                 AS raw_record
    FROM staging.stg_applicants s
)
SELECT
    uni_code, source_file, applicant_id, full_name, gender, dob,
    home_city, home_province, home_area_type, program_code,
    entry_test_marks, admission_date, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_applicants', uni_code, source_file, applicant_id, 'duplicate applicant_id', raw_record
FROM clean.applicants
WHERE rn > 1;

DELETE FROM clean.applicants WHERE rn > 1;
ALTER TABLE clean.applicants DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.applicants ADD PRIMARY KEY (applicant_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'applicants',
       (SELECT count(*) FROM staging.stg_applicants),
       (SELECT count(*) FROM clean.applicants),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_applicants'),
       'Deduped exact duplicate applicant_id rows; standardized gender/city/area/dates';

DROP TABLE IF EXISTS clean.admission_status CASCADE;
CREATE TABLE clean.admission_status AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                      AS uni_code,
        source_file,
        upper(btrim(applicant_id))                  AS applicant_id,
        initcap(lower(btrim(status)))               AS status,
        clean.safe_parse_numeric(merit_no)::int     AS merit_no,
        row_number() OVER (
            PARTITION BY upper(btrim(applicant_id))
            ORDER BY source_file, ctid
        )                                           AS rn,
        to_jsonb(s)                                 AS raw_record
    FROM staging.stg_admission_status s
)
SELECT uni_code, source_file, applicant_id, status, merit_no, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_admission_status', uni_code, source_file, applicant_id, 'duplicate applicant_id', raw_record
FROM clean.admission_status
WHERE rn > 1;

DELETE FROM clean.admission_status WHERE rn > 1;
ALTER TABLE clean.admission_status DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.admission_status ADD PRIMARY KEY (applicant_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'admission_status',
       (SELECT count(*) FROM staging.stg_admission_status),
       (SELECT count(*) FROM clean.admission_status),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_admission_status'),
       'Deduped exact duplicate applicant_id rows';

-- -----------------------------------------------------------------------------
