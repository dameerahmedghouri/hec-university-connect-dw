-- Collapse identical rows only. Conflicting keys stop the build.
CREATE OR REPLACE TABLE t09_dev.clean_facility_types AS
SELECT DISTINCT uni_code, UPPER(TRIM(facility_type_id)) AS facility_type_id,
       TRIM(facility_type_name) AS facility_type_name,
       UPPER(TRIM(facility_group)) AS facility_group, LOWER(TRIM(unit_name)) AS unit_name
FROM t09_stg.facility_types;

CREATE OR REPLACE TABLE t09_dev.clean_facilities AS
SELECT DISTINCT uni_code, UPPER(TRIM(snapshot_id)) AS snapshot_id,
       UPPER(TRIM(facility_type_id)) AS facility_type_id,
       SAFE_CAST(TRIM(year) AS INT64) AS year,
       SAFE_CAST(TRIM(units_available) AS INT64) AS units_available,
       SAFE_CAST(TRIM(capacity) AS INT64) AS capacity,
       SAFE_CAST(TRIM(occupied) AS INT64) AS occupied
FROM t09_stg.facilities;

CREATE OR REPLACE TABLE t09_dev.clean_hostels AS
SELECT DISTINCT uni_code, SAFE_CAST(TRIM(year) AS INT64) AS year,
       UPPER(TRIM(hostel_name)) AS hostel_name,
       SAFE_CAST(TRIM(rooms) AS INT64) AS rooms,
       SAFE_CAST(TRIM(capacity) AS INT64) AS capacity,
       SAFE_CAST(TRIM(students_living) AS INT64) AS students_living
FROM t09_stg.hostel_occupancy;

ASSERT (SELECT COUNT(*) = 0 FROM t09_dev.clean_facility_types
  WHERE COALESCE(facility_type_id,'') = '' OR COALESCE(facility_type_name,'') = ''
     OR COALESCE(facility_group,'') = '' OR COALESCE(unit_name,'') = '')
AS 'Missing type attributes';

ASSERT (SELECT COUNT(*) = 0 FROM t09_dev.clean_facilities f
  LEFT JOIN t09_dev.clean_facility_types d
    ON f.uni_code = d.uni_code AND f.facility_type_id = d.facility_type_id
  WHERE d.facility_type_id IS NULL OR COALESCE(f.snapshot_id,'') = ''
     OR COALESCE(f.year,0) NOT BETWEEN 1900 AND 2100
     OR COALESCE(f.units_available,-1) < 0 OR COALESCE(f.capacity,-1) < 0
     OR COALESCE(f.occupied,-1) NOT BETWEEN 0 AND f.capacity)
AS 'Invalid facility or missing local type';

ASSERT (SELECT COUNT(*) = 0 FROM t09_dev.clean_hostels
  WHERE COALESCE(hostel_name,'') = '' OR COALESCE(year,0) NOT BETWEEN 1900 AND 2100
     OR COALESCE(rooms,-1) < 0 OR COALESCE(capacity,-1) < 0
     OR COALESCE(students_living,-1) NOT BETWEEN 0 AND capacity)
AS 'Invalid hostel';

ASSERT NOT EXISTS (SELECT facility_type_id FROM
  (SELECT DISTINCT facility_type_id, facility_type_name, facility_group, unit_name
   FROM t09_dev.clean_facility_types)
  GROUP BY facility_type_id HAVING COUNT(*) > 1)
AS 'Conflicting type definitions';

ASSERT NOT EXISTS (SELECT uni_code, year, facility_type_id FROM t09_dev.clean_facilities
  GROUP BY uni_code, year, facility_type_id HAVING COUNT(*) > 1)
AS 'Conflicting facility snapshots';

ASSERT NOT EXISTS (SELECT snapshot_id FROM t09_dev.clean_facilities
  GROUP BY snapshot_id HAVING COUNT(*) > 1)
AS 'Repeated snapshot ID';

ASSERT NOT EXISTS (SELECT uni_code, year, hostel_name FROM t09_dev.clean_hostels
  GROUP BY uni_code, year, hostel_name HAVING COUNT(*) > 1)
AS 'Conflicting hostel records';
