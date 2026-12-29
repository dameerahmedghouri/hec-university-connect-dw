-- Dimension: one row per applicant (run after 02_clean_students.sql)
DROP TABLE IF EXISTS dim_student;
CREATE TABLE dim_student (
  student_key INTEGER PRIMARY KEY, student_id TEXT NOT NULL UNIQUE, uni_code TEXT,
  full_name TEXT, gender TEXT, dob TEXT, home_city TEXT, home_province TEXT, area_type TEXT);
INSERT INTO dim_student (student_id,uni_code,full_name,gender,dob,home_city,home_province,area_type)
SELECT student_id,uni_code,full_name,gender,dob,home_city,home_province,area_type
FROM clean_student ORDER BY student_id;
