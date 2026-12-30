-- Team 01: Students & Admissions — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T01_dim_student_count' AS test, ABS(count(*) - 2000) AS bad_rows FROM dw.dim_student
UNION ALL
SELECT 'T01_fact_admission_count', ABS(count(*) - 2600) FROM dw.fact_admission
UNION ALL
SELECT 'T01_reconcile_applicants', ABS((SELECT count(*) FROM staging.stg_applicants) - (SELECT count(*) FROM clean.applicants) - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_applicants'))
UNION ALL
SELECT 'T01_student_id_format', count(*) FROM dw.dim_student s JOIN dw.dim_university u ON u.university_key = s.university_key WHERE s.student_id !~ '^[A-Z]+-[0-9]{2}-[0-9]{5}$' OR split_part(s.student_id, '-', 1) <> u.uni_code
UNION ALL
SELECT 'T01_orphan_admission_keys', count(*) FROM dw.fact_admission f LEFT JOIN dw.dim_university u ON u.university_key = f.university_key LEFT JOIN dw.dim_program p ON p.program_key = f.program_key LEFT JOIN dw.dim_date d ON d.date_key = f.admission_date_key WHERE u.university_key IS NULL OR p.program_key IS NULL OR d.date_key IS NULL;

