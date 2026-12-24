-- Grain: one row per program per university (PRD A.5.4)
-- Source has no program mode, discipline, accreditation or history dates
CREATE OR REPLACE TABLE t02_dev.dim_program AS
SELECT
  ROW_NUMBER() OVER (ORDER BY uni_code, program_code) AS program_key,
  uni_code,
  program_code AS program_id,
  program_name AS program_title,
  department,
  school_name,
  degree_level,
  duration_years,
  total_credit_hours,
  TRUE AS is_current
FROM t02_dev.clean_programs;
