CREATE OR REPLACE TABLE t10_dev.clean_employers AS
SELECT DISTINCT uni_code, UPPER(TRIM(employer_id)) AS employer_id,
 TRIM(employer_name) AS employer_name, NULLIF(TRIM(industry),'None') AS industry,
 NULLIF(TRIM(city),'None') AS city, NULLIF(TRIM(employer_size),'None') AS employer_size
FROM t10_stg.employers;

CREATE OR REPLACE TABLE t10_dev.clean_graduates AS
SELECT DISTINCT uni_code, UPPER(TRIM(student_id)) AS student_id,
 SAFE_CAST(TRIM(graduation_year) AS INT64) AS graduation_year,
 SAFE_CAST(TRIM(final_cgpa) AS NUMERIC) AS final_cgpa
FROM t10_stg.graduates;

CREATE OR REPLACE TABLE t10_dev.clean_survey AS
WITH parsed AS (
 SELECT DISTINCT uni_code, UPPER(TRIM(placement_id)) AS placement_id,
 UPPER(TRIM(student_id)) AS student_id, UPPER(TRIM(employer_id)) AS employer_id,
 COALESCE(SAFE.PARSE_DATE('%Y-%m-%d',TRIM(job_start_date)),
          SAFE.PARSE_DATE('%d/%m/%Y',TRIM(job_start_date)),
          SAFE.PARSE_DATE('%d-%b-%Y',TRIM(job_start_date))) AS parsed_date,
 CASE WHEN REGEXP_CONTAINS(UPPER(TRIM(start_salary)), '^(PKR *)?([0-9]+|[0-9]{1,3}(,[0-9]{3})+)$')
 THEN SAFE_CAST(REPLACE(REPLACE(UPPER(TRIM(start_salary)),'PKR',''),',','') AS INT64) END AS salary,
 SAFE_CAST(TRIM(months_to_job) AS INT64) AS months,
 CASE WHEN UPPER(TRIM(status)) IN ('JOB','EMPLOYED') THEN 'Employed'
      WHEN UPPER(TRIM(status)) IN ('NOT EMPLOYED','UNEMPLOYED') THEN 'Not employed' END AS status
 FROM t10_stg.employment_survey
)
SELECT *, CASE WHEN status='Employed' THEN parsed_date END AS job_start_date,
 CASE WHEN status='Employed' THEN salary END AS start_salary_pkr,
 CASE WHEN status='Employed' THEN months END AS months_to_job
FROM parsed;

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.clean_survey
 WHERE status IS NULL OR parsed_date IS NULL OR salary IS NULL OR months IS NULL
 OR (status='Employed' AND (employer_id='E000' OR parsed_date<='1900-01-01' OR salary<=0 OR months<0))
 OR (status='Not employed' AND (employer_id!='E000' OR parsed_date!='1900-01-01' OR salary!=0 OR months!=0)))
AS 'Survey status and job measures';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.clean_graduates
 WHERE COALESCE(final_cgpa,-1) NOT BETWEEN 0 AND 4 OR COALESCE(graduation_year,0) NOT BETWEEN 2021 AND 2024
 OR COALESCE(student_id,'')='' OR SUBSTR(student_id,1,LENGTH(uni_code)+1)!=CONCAT(uni_code,'-'))
AS 'Graduate identifiers and ranges';

ASSERT (SELECT COUNT(*)=1200 AND COUNT(DISTINCT student_id)=1200 FROM t10_dev.clean_graduates)
AS 'One record per graduate';

ASSERT (SELECT COUNT(*)=1200 AND COUNT(DISTINCT student_id)=1200 AND COUNT(DISTINCT placement_id)=1200
 AND MIN(LENGTH(placement_id))>0 FROM t10_dev.clean_survey)
AS 'Unique survey and student keys';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.clean_survey s
 LEFT JOIN t10_dev.clean_graduates g USING (uni_code,student_id)
 LEFT JOIN t10_dev.clean_employers e ON s.uni_code=e.uni_code AND s.employer_id=e.employer_id
 WHERE g.student_id IS NULL OR e.employer_id IS NULL)
AS 'Local student and employer references';

ASSERT (SELECT COUNT(*)=55 AND MIN(LENGTH(employer_name))>0 FROM t10_dev.clean_employers)
 AND (SELECT COUNT(*)=11 FROM (SELECT DISTINCT employer_id,employer_name,industry,city,employer_size FROM t10_dev.clean_employers))
 AND (SELECT COUNT(DISTINCT employer_id)=11 FROM t10_dev.clean_employers)
AS 'Shared employer catalog agrees';
