-- One survey per graduate, including graduates without a placement.
CREATE OR REPLACE TABLE t10_dev.fact_alumni_placement AS
SELECT s.placement_id, s.uni_code, s.student_id, g.graduation_year, g.final_cgpa,
 s.employer_id, s.status, s.job_start_date,
 COALESCE(CAST(FORMAT_DATE('%Y%m%d',s.job_start_date) AS INT64),19000101) AS date_key,
 s.start_salary_pkr, s.months_to_job,
 CASE WHEN s.status='Employed' THEN 1 ELSE 0 END AS is_employed
FROM t10_dev.clean_survey s JOIN t10_dev.clean_graduates g USING (uni_code,student_id);

CREATE OR REPLACE VIEW t10_dev.v_alumni_outcomes AS
SELECT uni_code, graduation_year, COUNT(*) AS graduates, SUM(is_employed) AS employed,
 COUNT(*)-SUM(is_employed) AS not_employed, SAFE_DIVIDE(SUM(is_employed),COUNT(*)) AS employment_rate,
 AVG(start_salary_pkr) AS avg_salary_pkr, AVG(months_to_job) AS avg_months, AVG(final_cgpa) AS avg_cgpa
FROM t10_dev.fact_alumni_placement GROUP BY uni_code,graduation_year;

CREATE OR REPLACE VIEW t10_dev.v_employer_hires AS
SELECT uni_code, graduation_year, employer_id, employer_name, industry, city,
 COUNT(*) AS hires, SUM(start_salary_pkr) AS total_salary, SUM(months_to_job) AS total_months
FROM t10_dev.fact_alumni_placement JOIN t10_dev.dim_employer USING (employer_id)
WHERE is_employed=1 GROUP BY uni_code, graduation_year, employer_id, employer_name, industry, city;
