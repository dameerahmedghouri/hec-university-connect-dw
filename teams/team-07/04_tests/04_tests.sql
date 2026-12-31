-- Team 07: Scholarships — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T07_dim_scholarship_key_unique' AS test,
       count(*) - count(DISTINCT scholarship_id) AS bad_rows FROM dw.dim_scholarship
UNION ALL
SELECT 'T07_fact_scholarship_source_match',
       ABS((SELECT count(*) FROM dw.fact_scholarship_award)
           - (SELECT count(*) FROM clean.scholarship_awards))
UNION ALL
SELECT 'T07_amount_total_match', CASE WHEN (SELECT sum(amount_awarded_pkr) FROM clean.scholarship_awards) = (SELECT sum(amount_awarded_pkr) FROM dw.fact_scholarship_award) THEN 0 ELSE 1 END
UNION ALL
SELECT 'T07_valid_status', count(*) FROM dw.fact_scholarship_award WHERE award_status NOT IN ('Approved', 'Pending', 'Rejected')
UNION ALL
SELECT 'T07_orphan_scholarship_keys', count(*) FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_scholarship sp ON sp.scholarship_key = f.scholarship_key LEFT JOIN dw.dim_date d ON d.date_key = f.award_date_key WHERE s.student_key IS NULL OR sp.scholarship_key IS NULL OR d.date_key IS NULL;

