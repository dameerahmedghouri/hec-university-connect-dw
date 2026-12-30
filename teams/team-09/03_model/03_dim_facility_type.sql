-- All five universities share one type catalog.
CREATE OR REPLACE TABLE t09_dev.dim_facility_type AS
SELECT DISTINCT facility_type_id, facility_type_name, facility_group, unit_name
FROM t09_dev.clean_facility_types;
