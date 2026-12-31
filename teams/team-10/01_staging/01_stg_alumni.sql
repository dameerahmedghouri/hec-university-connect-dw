CREATE SCHEMA IF NOT EXISTS t10_stg;
CREATE SCHEMA IF NOT EXISTS t10_dev;
-- run.py loads strings in CSV order, prepending the source folder code.
CREATE OR REPLACE TABLE t10_stg.employers (
 uni_code STRING, employer_id STRING, employer_name STRING, industry STRING,
 city STRING, employer_size STRING
);
CREATE OR REPLACE TABLE t10_stg.graduates (
 uni_code STRING, student_id STRING, graduation_year STRING, final_cgpa STRING
);
CREATE OR REPLACE TABLE t10_stg.employment_survey (
 uni_code STRING, placement_id STRING, student_id STRING, employer_id STRING,
 job_start_date STRING, start_salary STRING, months_to_job STRING, status STRING
);
