-- Team 02 staging tables (raw data, all columns STRING)
CREATE SCHEMA IF NOT EXISTS t02_stg;

CREATE TABLE IF NOT EXISTS t02_stg.stg_programs (
  uni_code STRING,
  program_code STRING,
  program_name STRING,
  department STRING,
  school_name STRING,
  degree_level STRING,
  duration_years STRING,
  total_credit_hours STRING,
  source_file STRING
);

CREATE TABLE IF NOT EXISTS t02_stg.stg_university_programs (
  uni_code STRING,
  program_code STRING,
  year STRING,
  seats STRING,
  enrolled_count STRING,
  courses_offered STRING,
  source_file STRING
);
