CREATE SCHEMA IF NOT EXISTS t09_stg;
CREATE SCHEMA IF NOT EXISTS t09_dev;

-- run.py inserts CSV values as strings after these definitions.
CREATE OR REPLACE TABLE t09_stg.facility_types (
  uni_code STRING, facility_type_id STRING, facility_type_name STRING,
  facility_group STRING, unit_name STRING
);
CREATE OR REPLACE TABLE t09_stg.facilities (
  uni_code STRING, snapshot_id STRING, facility_type_id STRING, year STRING,
  units_available STRING, capacity STRING, occupied STRING
);
CREATE OR REPLACE TABLE t09_stg.hostel_occupancy (
  uni_code STRING, year STRING, hostel_name STRING, rooms STRING,
  capacity STRING, students_living STRING
);
