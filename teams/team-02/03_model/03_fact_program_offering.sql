-- Grain: one row per university, program and year
CREATE OR REPLACE TABLE t02_dev.fact_program_offering AS
SELECT
  d.program_key,
  o.uni_code,
  o.year,
  o.seats,
  o.enrolled_count,
  o.courses_offered
FROM t02_dev.clean_university_programs AS o
LEFT JOIN t02_dev.dim_program AS d
  ON d.uni_code = o.uni_code AND d.program_id = o.program_code;
