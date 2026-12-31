-- Team 09: Campus & Hostels — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 9. Team 09: Campus & Hostels
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.facility_types CASCADE;
CREATE TABLE clean.facility_types AS
SELECT DISTINCT ON (upper(btrim(facility_type_id)))
    upper(btrim(facility_type_id))                               AS facility_type_id,
    regexp_replace(btrim(facility_type_name), '\s+', ' ', 'g')   AS facility_type_name,
    initcap(lower(btrim(facility_group)))                        AS facility_group,
    lower(btrim(unit_name))                                      AS unit_name
FROM staging.stg_facility_types
ORDER BY upper(btrim(facility_type_id)), uni_code;

ALTER TABLE clean.facility_types ADD PRIMARY KEY (facility_type_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'facility_types',
       (SELECT count(*) FROM staging.stg_facility_types),
       (SELECT count(*) FROM clean.facility_types),
       0, 'Conformed 8 global facility types';

DROP TABLE IF EXISTS clean.facilities CASCADE;
CREATE TABLE clean.facilities AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    upper(btrim(snapshot_id))                              AS snapshot_id,
    upper(btrim(facility_type_id))                         AS facility_type_id,
    clean.safe_parse_numeric(year)::smallint               AS year,
    clean.safe_parse_numeric(units_available)::int         AS units_available,
    clean.safe_parse_numeric(capacity)::int                AS capacity,
    clean.safe_parse_numeric(occupied)::int                AS occupied
FROM staging.stg_facilities;

ALTER TABLE clean.facilities ADD PRIMARY KEY (snapshot_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'facilities',
       (SELECT count(*) FROM staging.stg_facilities),
       (SELECT count(*) FROM clean.facilities),
       0, 'Typed numeric columns';

DROP TABLE IF EXISTS clean.hostel_occupancy CASCADE;
CREATE TABLE clean.hostel_occupancy AS
SELECT
    upper(btrim(uni_code))                                 AS uni_code,
    clean.safe_parse_numeric(year)::smallint               AS year,
    regexp_replace(btrim(hostel_name), '\s+', ' ', 'g')    AS hostel_name,
    clean.safe_parse_numeric(rooms)::int                   AS rooms,
    clean.safe_parse_numeric(capacity)::int                AS capacity,
    clean.safe_parse_numeric(students_living)::int         AS students_living
FROM staging.stg_hostel_occupancy;

ALTER TABLE clean.hostel_occupancy ADD PRIMARY KEY (uni_code, year, hostel_name);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'hostel_occupancy',
       (SELECT count(*) FROM staging.stg_hostel_occupancy),
       (SELECT count(*) FROM clean.hostel_occupancy),
       0, 'Typed numeric columns and trimmed hostel names';

-- -----------------------------------------------------------------------------
