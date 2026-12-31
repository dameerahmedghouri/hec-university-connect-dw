-- Choose a graduation year with WHERE before grouping, or use all cohorts.
SELECT uni_code, COUNT(*) AS graduates, SUM(is_employed) AS employed,
 SAFE_DIVIDE(SUM(is_employed),COUNT(*)) AS employment_rate,
 AVG(start_salary_pkr) AS avg_start_salary_pkr, AVG(months_to_job) AS avg_months_to_job
FROM t10_dev.fact_alumni_placement GROUP BY uni_code ORDER BY employment_rate DESC;

SELECT employer_name,industry,SUM(hires) AS placements
FROM t10_dev.v_employer_hires GROUP BY employer_name,industry ORDER BY placements DESC;
