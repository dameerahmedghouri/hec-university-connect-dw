ASSERT (SELECT COUNT(*)>0 FROM t10_stg.employers)
 AND (SELECT COUNT(*)>0 FROM t10_stg.graduates)
 AND (SELECT COUNT(*)>0 FROM t10_stg.employment_survey)
AS 'Required source datasets';

ASSERT (SELECT COUNT(*)=COUNT(DISTINCT employer_id) AND MIN(LENGTH(employer_id))>0 FROM t10_dev.dim_employer)
AS 'Dimension key';

ASSERT (SELECT COUNT(*)=COUNT(DISTINCT placement_id)
 AND COUNT(*)=COUNT(DISTINCT student_id) FROM t10_dev.fact_alumni_placement)
AS 'Fact grain';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement f
 LEFT JOIN t10_dev.dim_employer e USING (employer_id) WHERE e.employer_name IS NULL)
AS 'No orphan employers';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement
 WHERE (is_employed=0 AND (date_key!=19000101 OR start_salary_pkr IS NOT NULL OR months_to_job IS NOT NULL OR job_start_date IS NOT NULL))
 OR (is_employed=1 AND (date_key=19000101 OR start_salary_pkr IS NULL OR months_to_job IS NULL)))
AS 'Unknown dates and missing measures';

ASSERT (SELECT SUM(graduates)=(SELECT COUNT(*) FROM t10_dev.fact_alumni_placement)
 AND SUM(employed)+SUM(not_employed)=SUM(graduates)
 AND MIN(employment_rate)>=0 AND MAX(employment_rate)<=1 FROM t10_dev.v_alumni_outcomes)
AS 'Cohort totals';

ASSERT NOT EXISTS (
 SELECT uni_code, graduation_year, COUNT(*) AS graduates, SUM(is_employed) AS employed
 FROM t10_dev.fact_alumni_placement
 GROUP BY uni_code, graduation_year
 EXCEPT
 SELECT uni_code, graduation_year, graduates, employed
 FROM t10_dev.v_alumni_outcomes
)
AND NOT EXISTS (
 SELECT uni_code, graduation_year, graduates, employed
 FROM t10_dev.v_alumni_outcomes
 EXCEPT
 SELECT uni_code, graduation_year, COUNT(*) AS graduates, SUM(is_employed) AS employed
 FROM t10_dev.fact_alumni_placement
 GROUP BY uni_code, graduation_year
)
AS 'Dynamic university and cohort coverage';

ASSERT (SELECT SUM(hires)=(SELECT SUM(is_employed) FROM t10_dev.fact_alumni_placement)
 AND SUM(total_salary)=(SELECT SUM(start_salary_pkr) FROM t10_dev.fact_alumni_placement
                        WHERE is_employed=1)
 FROM t10_dev.v_employer_hires)
AS 'Employer and salary totals';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement f JOIN t10_dev.clean_survey s USING(placement_id)
 WHERE f.student_id!=s.student_id OR f.uni_code!=s.uni_code OR f.employer_id!=s.employer_id OR f.status!=s.status
 OR COALESCE(f.start_salary_pkr,-1)!=COALESCE(s.start_salary_pkr,-1) OR COALESCE(f.months_to_job,-1)!=COALESCE(s.months_to_job,-1))
AS 'Clean to fact reconciliation';

ASSERT NOT EXISTS (
 SELECT 1 FROM t10_dev.clean_survey s
 LEFT JOIN t10_dev.fact_alumni_placement f USING (placement_id)
 WHERE f.placement_id IS NULL
)
AS 'Every clean placement is loaded';
