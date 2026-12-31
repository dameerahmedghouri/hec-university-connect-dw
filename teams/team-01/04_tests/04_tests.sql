-- Team 01: Students & Admissions — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T01_dim_student_source_match' AS test,
       ABS(count(*) - (SELECT count(DISTINCT student_id) FROM (
           SELECT student_id FROM clean.enrollments
           UNION ALL SELECT student_id FROM clean.exam_marks
           UNION ALL SELECT student_id FROM clean.fee_challans
           UNION ALL SELECT student_id FROM clean.scholarship_awards
           UNION ALL SELECT student_id FROM clean.graduates
           UNION ALL SELECT student_id FROM clean.employment_survey
       ) source_students)) AS bad_rows FROM dw.dim_student
UNION ALL
SELECT 'T01_fact_admission_source_match',
       ABS((SELECT count(*) FROM dw.fact_admission)
           - (SELECT count(*) FROM clean.applicants a
              JOIN clean.admission_status s USING (applicant_id)))
UNION ALL
SELECT 'T01_reconcile_applicants', ABS((SELECT count(*) FROM staging.stg_applicants) - (SELECT count(*) FROM clean.applicants) - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_applicants'))
UNION ALL
SELECT 'T01_student_id_format', count(*) FROM dw.dim_student s JOIN dw.dim_university u ON u.university_key = s.university_key WHERE s.student_id !~ '^[A-Z]+-[0-9]{2}-[0-9]{5}$' OR split_part(s.student_id, '-', 1) <> u.uni_code
UNION ALL
SELECT 'T01_orphan_admission_keys', count(*) FROM dw.fact_admission f LEFT JOIN dw.dim_university u ON u.university_key = f.university_key LEFT JOIN dw.dim_program p ON p.program_key = f.program_key LEFT JOIN dw.dim_date d ON d.date_key = f.admission_date_key WHERE u.university_key IS NULL OR p.program_key IS NULL OR d.date_key IS NULL;

