-- Team 07: Scholarships — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 7. Team 07: Scholarships
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.scholarship_programs CASCADE;
CREATE TABLE clean.scholarship_programs AS
SELECT DISTINCT ON (upper(btrim(scholarship_id)))
    upper(btrim(scholarship_id))                               AS scholarship_id,
    regexp_replace(btrim(scholarship_name), '\s+', ' ', 'g')   AS scholarship_name,
    CASE lower(btrim(scholarship_type))
        WHEN 'need-based' THEN 'Need-based'
        WHEN 'merit'      THEN 'Merit'
        WHEN 'sports'     THEN 'Sports'
        ELSE initcap(lower(btrim(scholarship_type)))
    END                                                        AS scholarship_type,
    regexp_replace(btrim(funder), '\s+', ' ', 'g')             AS funder,
    clean.safe_parse_numeric(max_amount_pkr)::numeric(12,2)    AS max_amount_pkr
FROM staging.stg_scholarship_programs
ORDER BY upper(btrim(scholarship_id)), uni_code;

ALTER TABLE clean.scholarship_programs ADD PRIMARY KEY (scholarship_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'scholarship_programs',
       (SELECT count(*) FROM staging.stg_scholarship_programs),
       (SELECT count(*) FROM clean.scholarship_programs),
       0, 'Conformed 8 global scholarship programs';

DROP TABLE IF EXISTS clean.scholarship_awards CASCADE;
CREATE TABLE clean.scholarship_awards AS
SELECT
    upper(btrim(uni_code))                                   AS uni_code,
    source_file,
    upper(btrim(award_id))                                   AS award_id,
    upper(btrim(student_id))                                 AS student_id,
    upper(btrim(scholarship_id))                             AS scholarship_id,
    clean.safe_parse_numeric(amount_awarded)::numeric(12,2)  AS amount_awarded_pkr,
    clean.safe_parse_date(award_date)                        AS award_date,
    initcap(lower(btrim(status)))                            AS status_name
FROM staging.stg_scholarship_awards;

ALTER TABLE clean.scholarship_awards ADD PRIMARY KEY (award_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'scholarship_awards',
       (SELECT count(*) FROM staging.stg_scholarship_awards),
       (SELECT count(*) FROM clean.scholarship_awards),
       0, 'Stripped commas; parsed mixed dates; standardized status casing';

-- -----------------------------------------------------------------------------
