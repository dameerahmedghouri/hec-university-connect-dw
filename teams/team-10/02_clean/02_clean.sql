-- Team 10: Alumni & Employment — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 10. Team 10: Alumni & Employment
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.employers CASCADE;
CREATE TABLE clean.employers AS
SELECT DISTINCT ON (upper(btrim(employer_id)))
    upper(btrim(employer_id))                                AS employer_id,
    regexp_replace(btrim(employer_name), '\s+', ' ', 'g')    AS employer_name,
    CASE WHEN upper(btrim(industry)) = 'NONE' THEN 'Unknown'
         ELSE regexp_replace(btrim(industry), '\s+', ' ', 'g') END AS industry,
    clean.normalize_city(city)                               AS city,
    CASE WHEN upper(btrim(employer_size)) = 'NONE' THEN 'Unknown'
         ELSE initcap(lower(btrim(employer_size))) END       AS employer_size
FROM staging.stg_employers
ORDER BY upper(btrim(employer_id)), uni_code;

ALTER TABLE clean.employers ADD PRIMARY KEY (employer_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'employers',
       (SELECT count(*) FROM staging.stg_employers),
       (SELECT count(*) FROM clean.employers),
       0, 'Conformed 11 global employers including E000 (Not Employed)';

DROP TABLE IF EXISTS clean.graduates CASCADE;
CREATE TABLE clean.graduates AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(student_id))                               AS student_id,
    clean.safe_parse_numeric(graduation_year)::smallint    AS graduation_year,
    clean.safe_parse_numeric(final_cgpa)::numeric(4,2)     AS final_cgpa
FROM staging.stg_graduates;

ALTER TABLE clean.graduates ADD PRIMARY KEY (student_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'graduates',
       (SELECT count(*) FROM staging.stg_graduates),
       (SELECT count(*) FROM clean.graduates),
       0, 'Typed graduation_year and final_cgpa';

DROP TABLE IF EXISTS clean.employment_survey CASCADE;
CREATE TABLE clean.employment_survey AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(placement_id))                             AS placement_id,
    upper(btrim(student_id))                               AS student_id,
    upper(btrim(employer_id))                              AS employer_id,
    clean.safe_parse_date(job_start_date)                  AS job_start_date,
    clean.safe_parse_numeric(start_salary)::numeric(12,2)  AS start_salary_pkr,
    clean.safe_parse_numeric(months_to_job)::smallint      AS months_to_job,
    CASE lower(btrim(status))
        WHEN 'job'          THEN 'Employed'
        WHEN 'employed'     THEN 'Employed'
        WHEN 'not employed' THEN 'Unemployed'
        WHEN 'unemployed'   THEN 'Unemployed'
        ELSE initcap(lower(btrim(status)))
    END                                                    AS employment_status
FROM staging.stg_employment_survey;

ALTER TABLE clean.employment_survey ADD PRIMARY KEY (placement_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'employment_survey',
       (SELECT count(*) FROM staging.stg_employment_survey),
       (SELECT count(*) FROM clean.employment_survey),
       0, 'Stripped PKR & commas; standardized status (Job/employed->Employed, Not Employed->Unemployed)';
