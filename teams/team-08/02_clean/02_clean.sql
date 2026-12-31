-- Team 08: Research & Publications — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 8. Team 08: Research & Publications
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.journals CASCADE;
CREATE TABLE clean.journals AS
SELECT DISTINCT ON (upper(btrim(journal_id)))
    upper(btrim(journal_id))                               AS journal_id,
    regexp_replace(btrim(journal_name), '\s+', ' ', 'g')   AS journal_name,
    regexp_replace(btrim(publisher), '\s+', ' ', 'g')      AS publisher,
    regexp_replace(btrim(country), '\s+', ' ', 'g')        AS country,
    upper(btrim(quartile))                                 AS quartile
FROM staging.stg_journals
ORDER BY upper(btrim(journal_id)), uni_code;

ALTER TABLE clean.journals ADD PRIMARY KEY (journal_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'journals',
       (SELECT count(*) FROM staging.stg_journals),
       (SELECT count(*) FROM clean.journals),
       0, 'Conformed 10 global journals';

DROP TABLE IF EXISTS clean.publications CASCADE;
CREATE TABLE clean.publications AS
SELECT
    upper(btrim(uni_code))                                   AS uni_code,
    upper(btrim(paper_id))                                   AS paper_id,
    upper(btrim(journal_id))                                 AS journal_id,
    clean.safe_parse_date(publication_date)                  AS publication_date,
    regexp_replace(btrim(paper_title), '\s+', ' ', 'g')      AS paper_title,
    clean.safe_parse_numeric(citations)::int                 AS citations_count,
    clean.safe_parse_numeric(impact_factor)::numeric(6,3)    AS impact_factor,
    (NULLIF(btrim(impact_factor), '') IS NULL)               AS missing_impact_factor_flag,
    clean.safe_parse_numeric(author_count)::smallint         AS author_count
FROM staging.stg_publications;

ALTER TABLE clean.publications ADD PRIMARY KEY (paper_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'publications',
       (SELECT count(*) FROM staging.stg_publications),
       (SELECT count(*) FROM clean.publications),
       0,
       (SELECT count(*) FROM clean.publications WHERE missing_impact_factor_flag),
       'Stripped citations text; parsed mixed dates; flagged missing impact_factor';

DROP TABLE IF EXISTS clean.paper_authors CASCADE;
CREATE TABLE clean.paper_authors AS
SELECT
    upper(btrim(uni_code))                                AS uni_code,
    upper(btrim(paper_id))                                AS paper_id,
    upper(btrim(faculty_id))                              AS faculty_id,
    clean.safe_parse_numeric(author_order)::smallint      AS author_order
FROM staging.stg_paper_authors;

ALTER TABLE clean.paper_authors ADD PRIMARY KEY (paper_id, faculty_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'paper_authors',
       (SELECT count(*) FROM staging.stg_paper_authors),
       (SELECT count(*) FROM clean.paper_authors),
       0, 'Trimmed/uppercased keys; typed author_order';

-- -----------------------------------------------------------------------------
