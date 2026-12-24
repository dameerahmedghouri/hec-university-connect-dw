-- Dashboard view: offering facts with program details
CREATE OR REPLACE VIEW t02_dev.v_program_dashboard AS
SELECT
  f.uni_code,
  d.program_id,
  d.program_title,
  d.department,
  f.year,
  f.seats,
  f.enrolled_count,
  f.courses_offered
FROM t02_dev.fact_program_offering AS f
JOIN t02_dev.dim_program AS d
  ON d.program_key = f.program_key;
