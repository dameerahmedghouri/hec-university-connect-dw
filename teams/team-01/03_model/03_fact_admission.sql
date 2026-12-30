-- Run after 03_dim_student.sql
-- Grain: one row per applicant
DROP TABLE IF EXISTS fact_admission;
CREATE TABLE fact_admission AS
SELECT d.student_key, c.uni_code, c.program_code,
  CAST(REPLACE(c.admission_date,'-','') AS INTEGER) AS date_key,
  TRIM(s.status) AS status, CAST(s.merit_no AS INTEGER) AS merit_no, c.entry_test_marks,
  1 AS applications, CASE WHEN TRIM(s.status)='Admitted' THEN 1 ELSE 0 END AS admitted
FROM clean_student c
JOIN dim_student d ON d.student_id=c.student_id
JOIN (SELECT DISTINCT * FROM stg_admission_status) s ON TRIM(s.applicant_id)=c.student_id;
