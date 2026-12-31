-- Team 06: Tuition Fees — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 6. Team 06: Tuition Fees (Fee Types, Challans, Bank Payments)
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.fee_types CASCADE;
CREATE TABLE clean.fee_types AS
SELECT DISTINCT ON (upper(btrim(fee_type_id)))
    upper(btrim(fee_type_id))                            AS fee_type_id,
    regexp_replace(btrim(fee_type_name), '\s+', ' ', 'g') AS fee_type_name,
    initcap(lower(btrim(fee_category)))                  AS fee_category,
    (btrim(is_refundable_flag) IN ('1', 'true', 'TRUE', 'Yes', 'Y')) AS is_refundable
FROM staging.stg_fee_types
ORDER BY upper(btrim(fee_type_id)), uni_code;

ALTER TABLE clean.fee_types ADD PRIMARY KEY (fee_type_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'fee_types',
       (SELECT count(*) FROM staging.stg_fee_types),
       (SELECT count(*) FROM clean.fee_types),
       0, 'Conformed 6 global fee types';

DROP TABLE IF EXISTS clean.fee_challans CASCADE;
CREATE TABLE clean.fee_challans AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(challan_no))                               AS challan_no,
    upper(btrim(student_id))                               AS student_id,
    upper(btrim(fee_type_id))                              AS fee_type_id,
    clean.safe_parse_numeric(amount_due)::numeric(12,2)    AS amount_due_pkr,
    clean.safe_parse_date(due_date)                        AS due_date,
    clean.normalize_semester(semester)                     AS semester_code
FROM staging.stg_fee_challans;

ALTER TABLE clean.fee_challans ADD PRIMARY KEY (challan_no);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'fee_challans',
       (SELECT count(*) FROM staging.stg_fee_challans),
       (SELECT count(*) FROM clean.fee_challans),
       0, 'Stripped commas from amount_due; normalized semester_code';

DROP TABLE IF EXISTS clean.bank_payments CASCADE;
CREATE TABLE clean.bank_payments AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(payment_id))                               AS payment_id,
    upper(btrim(challan_no))                               AS challan_no,
    clean.safe_parse_numeric(amount_paid)::numeric(12,2)   AS amount_paid_pkr,
    clean.safe_parse_date(payment_date)                    AS payment_date,
    clean.normalize_bank(bank)                             AS bank_name
FROM staging.stg_bank_payments;

ALTER TABLE clean.bank_payments ADD PRIMARY KEY (payment_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'bank_payments',
       (SELECT count(*) FROM staging.stg_bank_payments),
       (SELECT count(*) FROM clean.bank_payments),
       0, 'Standardized bank names (HBL/NBP/UBL/ABL/Meezan)';

-- -----------------------------------------------------------------------------
