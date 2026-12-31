-- Team 03: Faculty Directory — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 3. Team 03: Faculty & Faculty Yearly
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.faculty CASCADE;
CREATE TABLE clean.faculty AS
WITH ranked AS (
    SELECT
        upper(btrim(uni_code))                                    AS uni_code,
        source_file,
        upper(btrim(faculty_id))                                  AS faculty_id,
        initcap(regexp_replace(btrim(name), '\s+', ' ', 'g'))     AS full_name,
        clean.normalize_gender(gender)                            AS gender,
        clean.normalize_degree(highest_degree)                    AS highest_degree,
        COALESCE(NULLIF(btrim(designation), ''), 'Unknown')       AS designation,
        (NULLIF(btrim(designation), '') IS NULL)                  AS missing_designation_flag,
        regexp_replace(btrim(department), '\s+', ' ', 'g')        AS department,
        clean.safe_parse_date(joining_date)                       AS joining_date,
        clean.safe_parse_numeric(current_salary)::numeric(12,2)   AS current_salary_pkr,
        row_number() OVER (
            PARTITION BY upper(btrim(faculty_id))
            ORDER BY source_file, ctid
        )                                                         AS rn,
        to_jsonb(s)                                               AS raw_record
    FROM staging.stg_faculty s
)
SELECT
    uni_code, source_file, faculty_id, full_name, gender, highest_degree,
    designation, missing_designation_flag, department, joining_date,
    current_salary_pkr, rn, raw_record
FROM ranked;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_faculty', uni_code, source_file, faculty_id, 'duplicate faculty_id', raw_record
FROM clean.faculty
WHERE rn > 1;

DELETE FROM clean.faculty WHERE rn > 1;
ALTER TABLE clean.faculty DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.faculty ADD PRIMARY KEY (faculty_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'faculty',
       (SELECT count(*) FROM staging.stg_faculty),
       (SELECT count(*) FROM clean.faculty),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_faculty'),
       (SELECT count(*) FROM clean.faculty WHERE missing_designation_flag),
       'Deduped faculty_id; normalized gender/degree/salary; flagged missing designations as Unknown';

DROP TABLE IF EXISTS clean.faculty_yearly CASCADE;
CREATE TABLE clean.faculty_yearly AS
SELECT
    upper(btrim(uni_code))                               AS uni_code,
    upper(btrim(faculty_year_id))                        AS faculty_year_id,
    upper(btrim(faculty_id))                             AS faculty_id,
    clean.safe_parse_numeric(year)::smallint             AS year,
    clean.safe_parse_numeric(salary_pkr)::numeric(12,2)  AS salary_pkr,
    clean.safe_parse_numeric(courses_taught)::smallint   AS courses_taught,
    clean.safe_parse_numeric(years_experience)::smallint AS years_experience
FROM staging.stg_faculty_yearly;

ALTER TABLE clean.faculty_yearly ADD PRIMARY KEY (faculty_year_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'faculty_yearly',
       (SELECT count(*) FROM staging.stg_faculty_yearly),
       (SELECT count(*) FROM clean.faculty_yearly),
       0, 'Typed numeric columns';

-- -----------------------------------------------------------------------------
