-- Team 02: Academic Programs — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 2. Team 02: Programs & University Programs
-- -----------------------------------------------------------------------------
INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_programs', upper(btrim(uni_code)), source_file, upper(btrim(program_code)),
       'excluded alias BS-CS (duplicates BSCS with zero offerings)', to_jsonb(s)
FROM staging.stg_programs s
WHERE upper(btrim(program_code)) = 'BS-CS';

DROP TABLE IF EXISTS clean.programs CASCADE;
CREATE TABLE clean.programs AS
SELECT DISTINCT ON (upper(btrim(program_code)))
    upper(btrim(program_code))                               AS program_code,
    regexp_replace(btrim(program_name), '\s+', ' ', 'g')     AS program_name,
    regexp_replace(btrim(department), '\s+', ' ', 'g')       AS department,
    regexp_replace(btrim(school_name), '\s+', ' ', 'g')      AS school_name,
    upper(btrim(degree_level))                               AS degree_level,
    clean.safe_parse_numeric(duration_years)::smallint       AS duration_years,
    clean.safe_parse_numeric(total_credit_hours)::smallint   AS total_credit_hours
FROM staging.stg_programs
WHERE upper(btrim(program_code)) <> 'BS-CS'
ORDER BY upper(btrim(program_code)), uni_code;

ALTER TABLE clean.programs ADD PRIMARY KEY (program_code);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'programs',
       (SELECT count(*) FROM staging.stg_programs),
       (SELECT count(*) FROM clean.programs),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_programs'),
       'Excluded BS-CS alias (5 rows); conformed 8 canonical programs across 5 universities; stripped hrs suffix';

DROP TABLE IF EXISTS clean.university_programs CASCADE;
CREATE TABLE clean.university_programs AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(program_code))                             AS program_code,
    clean.safe_parse_numeric(year)::smallint               AS year,
    clean.safe_parse_numeric(seats)::int                   AS seats,
    clean.safe_parse_numeric(enrolled_count)::int          AS enrolled_count,
    clean.safe_parse_numeric(courses_offered)::int         AS courses_offered
FROM staging.stg_university_programs;

ALTER TABLE clean.university_programs ADD PRIMARY KEY (uni_code, program_code, year);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'university_programs',
       (SELECT count(*) FROM staging.stg_university_programs),
       (SELECT count(*) FROM clean.university_programs),
       0, 'Typed numeric columns';

-- -----------------------------------------------------------------------------
