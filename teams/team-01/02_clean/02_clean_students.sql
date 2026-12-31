-- Team 01: final cleaning + model + tests (SQLite, run on stg_ tables)
DROP TABLE IF EXISTS clean_student;
CREATE TABLE clean_student AS
SELECT DISTINCT
  TRIM(applicant_id) AS student_id,
  university_code AS uni_code,
  (WITH RECURSIVE w(rest,out) AS (
    SELECT LOWER(TRIM(name))||' ', ''
    UNION ALL SELECT SUBSTR(rest,INSTR(rest,' ')+1),
      out||UPPER(SUBSTR(rest,1,1))||SUBSTR(rest,2,INSTR(rest,' ')-1) FROM w WHERE rest<>'')
    SELECT TRIM(out) FROM w WHERE rest='') AS full_name,
  CASE WHEN LOWER(TRIM(gender)) IN ('f','female') THEN 'Female'
       WHEN LOWER(TRIM(gender)) IN ('m','male') THEN 'Male' END AS gender,
  CASE
    WHEN dob LIKE '____-__-__' THEN dob
    WHEN dob LIKE '__/__/____' THEN SUBSTR(dob,7,4)||'-'||SUBSTR(dob,4,2)||'-'||SUBSTR(dob,1,2)
    WHEN dob LIKE '__-___-____' THEN SUBSTR(dob,8,4)||'-'||CASE SUBSTR(dob,4,3) WHEN 'Jan' THEN '01' WHEN 'Feb' THEN '02' WHEN 'Mar' THEN '03' WHEN 'Apr' THEN '04' WHEN 'May' THEN '05' WHEN 'Jun' THEN '06' WHEN 'Jul' THEN '07' WHEN 'Aug' THEN '08' WHEN 'Sep' THEN '09' WHEN 'Oct' THEN '10' WHEN 'Nov' THEN '11' WHEN 'Dec' THEN '12' END||'-'||SUBSTR(dob,1,2)
  END AS dob,
  CASE UPPER(TRIM(home_city))
    WHEN 'FSD' THEN 'Faisalabad' WHEN 'HYD' THEN 'Hyderabad' WHEN 'ISB' THEN 'Islamabad'
    WHEN 'KHI' THEN 'Karachi' WHEN 'LHR' THEN 'Lahore' WHEN 'MUX' THEN 'Multan'
    WHEN 'PEW' THEN 'Peshawar' WHEN 'PINDI' THEN 'Rawalpindi' WHEN 'SKR' THEN 'Sukkur'
    ELSE (WITH RECURSIVE w(rest,out) AS (
    SELECT LOWER(TRIM(home_city))||' ', ''
    UNION ALL SELECT SUBSTR(rest,INSTR(rest,' ')+1),
      out||UPPER(SUBSTR(rest,1,1))||SUBSTR(rest,2,INSTR(rest,' ')-1) FROM w WHERE rest<>'')
    SELECT TRIM(out) FROM w WHERE rest='') END AS home_city,
  TRIM(home_province) AS home_province,
  (WITH RECURSIVE w(rest,out) AS (
    SELECT LOWER(TRIM(home_area_type))||' ', ''
    UNION ALL SELECT SUBSTR(rest,INSTR(rest,' ')+1),
      out||UPPER(SUBSTR(rest,1,1))||SUBSTR(rest,2,INSTR(rest,' ')-1) FROM w WHERE rest<>'')
    SELECT TRIM(out) FROM w WHERE rest='') AS area_type,
  UPPER(TRIM(program_code)) AS program_code,
  CAST(entry_test_marks AS REAL) AS entry_test_marks,
  CASE
    WHEN admission_date LIKE '____-__-__' THEN admission_date
    WHEN admission_date LIKE '__/__/____' THEN SUBSTR(admission_date,7,4)||'-'||SUBSTR(admission_date,4,2)||'-'||SUBSTR(admission_date,1,2)
    WHEN admission_date LIKE '__-___-____' THEN SUBSTR(admission_date,8,4)||'-'||CASE SUBSTR(admission_date,4,3) WHEN 'Jan' THEN '01' WHEN 'Feb' THEN '02' WHEN 'Mar' THEN '03' WHEN 'Apr' THEN '04' WHEN 'May' THEN '05' WHEN 'Jun' THEN '06' WHEN 'Jul' THEN '07' WHEN 'Aug' THEN '08' WHEN 'Sep' THEN '09' WHEN 'Oct' THEN '10' WHEN 'Nov' THEN '11' WHEN 'Dec' THEN '12' END||'-'||SUBSTR(admission_date,1,2)
  END AS admission_date
FROM stg_applicants;

