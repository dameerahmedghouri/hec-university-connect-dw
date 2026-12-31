-- One row per university, year and facility type.
CREATE OR REPLACE TABLE t09_dev.fact_facility_snapshot AS
SELECT snapshot_id, uni_code, year, year * 10000 + 101 AS date_key,
       facility_type_id, units_available, capacity, occupied
FROM t09_dev.clean_facilities;

-- Separate annual detail. Never append these rows to the FT04 snapshot.
CREATE OR REPLACE TABLE t09_dev.fact_hostel_occupancy AS
SELECT uni_code, year, year * 10000 + 101 AS date_key,
       hostel_name, rooms, capacity, students_living
FROM t09_dev.clean_hostels;

CREATE OR REPLACE VIEW t09_dev.v_facility_ratios AS
SELECT f.*, d.facility_type_name, d.facility_group, d.unit_name,
       f.capacity - f.occupied AS unused_capacity,
       SAFE_DIVIDE(f.occupied, f.capacity) AS utilization_ratio
FROM t09_dev.fact_facility_snapshot f
JOIN t09_dev.dim_facility_type d ON d.facility_type_id = f.facility_type_id;

CREATE OR REPLACE VIEW t09_dev.v_hostel_ratios AS
SELECT uni_code, year, SUM(rooms) AS rooms, SUM(capacity) AS beds,
       SUM(students_living) AS residents, SUM(capacity - students_living) AS vacant_beds,
       SAFE_DIVIDE(SUM(students_living), SUM(capacity)) AS occupancy_ratio
FROM t09_dev.fact_hostel_occupancy
GROUP BY uni_code, year;
