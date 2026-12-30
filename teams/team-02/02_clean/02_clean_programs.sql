-- Team 02 cleaning: reads t02_stg, writes t02_dev (staging stays untouched)
CREATE SCHEMA IF NOT EXISTS t02_dev;

-- BS-CS is excluded: it repeats BSCS (B.S. Computer Science) and has no offerings
CREATE OR REPLACE TABLE t02_dev.clean_programs AS
SELECT
  UPPER(TRIM(uni_code)) AS uni_code,
  UPPER(TRIM(program_code)) AS program_code,
  TRIM(program_name) AS program_name,
  TRIM(department) AS department,
  TRIM(school_name) AS school_name,
  UPPER(TRIM(degree_level)) AS degree_level,
  CAST(TRIM(duration_years) AS INT64) AS duration_years,
  CAST(TRIM(REPLACE(LOWER(total_credit_hours), 'hrs', '')) AS INT64) AS total_credit_hours
FROM t02_stg.stg_programs
WHERE UPPER(TRIM(program_code)) <> 'BS-CS';

CREATE OR REPLACE TABLE t02_dev.clean_university_programs AS
SELECT
  UPPER(TRIM(uni_code)) AS uni_code,
  UPPER(TRIM(program_code)) AS program_code,
  CAST(TRIM(year) AS INT64) AS year,
  CAST(TRIM(seats) AS INT64) AS seats,
  CAST(TRIM(enrolled_count) AS INT64) AS enrolled_count,
  CAST(TRIM(courses_offered) AS INT64) AS courses_offered
FROM t02_stg.stg_university_programs;
