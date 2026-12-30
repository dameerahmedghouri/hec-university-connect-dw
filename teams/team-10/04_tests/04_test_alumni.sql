ASSERT (SELECT COUNT(*)=55 FROM t10_stg.employers) AND (SELECT COUNT(*)=1200 FROM t10_stg.graduates)
 AND (SELECT COUNT(*)=1200 FROM t10_stg.employment_survey)
AS 'Staging baseline';

ASSERT (SELECT COUNT(*)=11 AND COUNT(DISTINCT employer_id)=11 AND MIN(LENGTH(employer_id))>0 FROM t10_dev.dim_employer)
AS 'Dimension key';

ASSERT (SELECT COUNT(*)=1200 AND COUNT(DISTINCT placement_id)=1200 AND COUNT(DISTINCT student_id)=1200 FROM t10_dev.fact_alumni_placement)
AS 'Fact grain';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement f
 LEFT JOIN t10_dev.dim_employer e USING (employer_id) WHERE e.employer_name IS NULL)
AS 'No orphan employers';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement
 WHERE (is_employed=0 AND (date_key!=19000101 OR start_salary_pkr IS NOT NULL OR months_to_job IS NOT NULL OR job_start_date IS NOT NULL))
 OR (is_employed=1 AND (date_key=19000101 OR start_salary_pkr IS NULL OR months_to_job IS NULL)))
AS 'Unknown dates and missing measures';

ASSERT (SELECT COUNT(*)=20 AND SUM(graduates)=1200 AND SUM(employed)=967 AND SUM(not_employed)=233
 AND MIN(employment_rate)>=0 AND MAX(employment_rate)<=1 FROM t10_dev.v_alumni_outcomes)
AS 'Cohort totals';

ASSERT (SELECT COUNT(*)=5 FROM (SELECT uni_code FROM t10_dev.v_alumni_outcomes
 GROUP BY uni_code HAVING SUM(graduates)=240 AND COUNT(*)=4))
AS 'Campus coverage';

ASSERT (SELECT SUM(hires)=967 AND SUM(total_salary)=138259791 FROM t10_dev.v_employer_hires)
AS 'Employer and salary totals';

ASSERT (SELECT COUNT(*)=0 FROM t10_dev.fact_alumni_placement f JOIN t10_dev.clean_survey s USING(placement_id)
 WHERE f.student_id!=s.student_id OR f.uni_code!=s.uni_code OR f.employer_id!=s.employer_id OR f.status!=s.status
 OR COALESCE(f.start_salary_pkr,-1)!=COALESCE(s.start_salary_pkr,-1) OR COALESCE(f.months_to_job,-1)!=COALESCE(s.months_to_job,-1))
AS 'Clean to fact reconciliation';

ASSERT (SELECT COUNT(*)=1 FROM t10_dev.fact_alumni_placement WHERE placement_id='PL-KU-0001'
 AND date_key=20240705 AND start_salary_pkr=72484 AND months_to_job=4)
AS 'Day first date and formatted salary';
