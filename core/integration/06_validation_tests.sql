-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 06: Automated Data Quality, Reconciliation & Integrity Test Suite
-- =============================================================================
-- Every test MUST return bad_rows = 0 (status = 'PASS').
-- =============================================================================

WITH tests AS (
    -- 0. Exact official spec table count (12 dims + 10 facts + 1 bridge = 23)
    SELECT 'S01' AS test_id, 'Exact spec: 12 dim tables in dw' AS test_name,
           ABS((SELECT count(*) FROM information_schema.tables
                WHERE table_schema = 'dw' AND table_type = 'BASE TABLE' AND table_name LIKE 'dim_%') - 12)::bigint AS bad_rows
    UNION ALL
    SELECT 'S02', 'Exact spec: 10 fact tables in dw',
           ABS((SELECT count(*) FROM information_schema.tables
                WHERE table_schema = 'dw' AND table_type = 'BASE TABLE' AND table_name LIKE 'fact_%') - 10)
    UNION ALL
    SELECT 'S03', 'Exact spec: 1 bridge table in dw',
           ABS((SELECT count(*) FROM information_schema.tables
                WHERE table_schema = 'dw' AND table_type = 'BASE TABLE' AND table_name LIKE 'bridge_%') - 1)
    UNION ALL
    SELECT 'S04', 'Exact spec: 23 total base tables in dw',
           ABS((SELECT count(*) FROM information_schema.tables
                WHERE table_schema = 'dw' AND table_type = 'BASE TABLE') - 23)
    UNION ALL
    SELECT 'S05', 'One current row per Type 2 natural key',
           (SELECT count(*) FROM (
               SELECT program_code FROM dw.dim_program
               GROUP BY program_code
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
           + (SELECT count(*) FROM (
               SELECT faculty_id FROM dw.dim_faculty
               GROUP BY faculty_id
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
           + (SELECT count(*) FROM (
               SELECT student_id FROM dw.dim_student
               GROUP BY student_id
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
           + (SELECT count(*) FROM (
               SELECT scholarship_id FROM dw.dim_scholarship
               GROUP BY scholarship_id
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
           + (SELECT count(*) FROM (
               SELECT journal_id FROM dw.dim_journal
               GROUP BY journal_id
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
           + (SELECT count(*) FROM (
               SELECT employer_id FROM dw.dim_employer
               GROUP BY employer_id
               HAVING count(*) FILTER (WHERE is_current) <> 1
           ) x)
    UNION ALL
    SELECT 'S06', 'SCD2 ranges are valid and do not overlap',
           (SELECT count(*) FROM dw.dim_program
            WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_faculty
              WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_student
              WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_scholarship
              WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_journal
              WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_employer
              WHERE effective_to IS NOT NULL AND effective_to < effective_from)
           + (SELECT count(*) FROM dw.dim_program a JOIN dw.dim_program b
              ON a.program_code=b.program_code AND a.program_key < b.program_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))
           + (SELECT count(*) FROM dw.dim_faculty a JOIN dw.dim_faculty b
              ON a.faculty_id=b.faculty_id AND a.faculty_key < b.faculty_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))
           + (SELECT count(*) FROM dw.dim_student a JOIN dw.dim_student b
              ON a.student_id=b.student_id AND a.student_key < b.student_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))
           + (SELECT count(*) FROM dw.dim_scholarship a JOIN dw.dim_scholarship b
              ON a.scholarship_id=b.scholarship_id AND a.scholarship_key < b.scholarship_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))
           + (SELECT count(*) FROM dw.dim_journal a JOIN dw.dim_journal b
              ON a.journal_id=b.journal_id AND a.journal_key < b.journal_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))
           + (SELECT count(*) FROM dw.dim_employer a JOIN dw.dim_employer b
              ON a.employer_id=b.employer_id AND a.employer_key < b.employer_key
              AND a.effective_from <= coalesce(b.effective_to, DATE 'infinity')
              AND b.effective_from <= coalesce(a.effective_to, DATE 'infinity'))

    -- 1. Staging-to-clean reconciliation (staging = clean + rejected)
    UNION ALL
    SELECT 'R01', 'Reconcile stg_applicants = clean + rejected',
           ABS((SELECT count(*) FROM staging.stg_applicants)
               - (SELECT count(*) FROM clean.applicants)
               - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_applicants'))
    UNION ALL
    SELECT 'R02', 'Reconcile stg_admission_status = clean + rejected',
           ABS((SELECT count(*) FROM staging.stg_admission_status)
               - (SELECT count(*) FROM clean.admission_status)
               - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_admission_status'))
    UNION ALL
    SELECT 'R03', 'Reconcile stg_faculty = clean + rejected',
           ABS((SELECT count(*) FROM staging.stg_faculty)
               - (SELECT count(*) FROM clean.faculty)
               - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_faculty'))
    UNION ALL
    SELECT 'R04', 'Reconcile stg_exam_marks = clean + rejected',
           ABS((SELECT count(*) FROM staging.stg_exam_marks)
               - (SELECT count(*) FROM clean.exam_marks)
               - (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_exam_marks'))
    UNION ALL
    SELECT 'R05', 'Reconcile fact_fee_payment = fee_challans (6,000)',
           ABS((SELECT count(*) FROM dw.fact_fee_payment) - (SELECT count(*) FROM clean.fee_challans))
    UNION ALL
    SELECT 'R06', 'Reconcile fact_scholarship_award = staging (750)',
           ABS((SELECT count(*) FROM dw.fact_scholarship_award) - (SELECT count(*) FROM staging.stg_scholarship_awards))
    UNION ALL
    SELECT 'R07', 'Reconcile bridge_paper_author = staging (1,631)',
           ABS((SELECT count(*) FROM dw.bridge_paper_author) - (SELECT count(*) FROM staging.stg_paper_authors))

    -- 2. Expected canonical row counts
    UNION ALL
    SELECT 'C01', 'Every staged university has a dimension row',
           (SELECT count(*) FROM (
               SELECT DISTINCT upper(btrim(uni_code)) AS uni_code
               FROM (
                   SELECT uni_code FROM staging.stg_applicants
                   UNION ALL SELECT uni_code FROM staging.stg_admission_status
                   UNION ALL SELECT uni_code FROM staging.stg_programs
                   UNION ALL SELECT uni_code FROM staging.stg_university_programs
                   UNION ALL SELECT uni_code FROM staging.stg_faculty
                   UNION ALL SELECT uni_code FROM staging.stg_faculty_yearly
                   UNION ALL SELECT uni_code FROM staging.stg_course_sections
                   UNION ALL SELECT uni_code FROM staging.stg_enrollments
                   UNION ALL SELECT uni_code FROM staging.stg_exam_marks
                   UNION ALL SELECT uni_code FROM staging.stg_grade_scale
                   UNION ALL SELECT uni_code FROM staging.stg_fee_types
                   UNION ALL SELECT uni_code FROM staging.stg_fee_challans
                   UNION ALL SELECT uni_code FROM staging.stg_bank_payments
                   UNION ALL SELECT uni_code FROM staging.stg_scholarship_programs
                   UNION ALL SELECT uni_code FROM staging.stg_scholarship_awards
                   UNION ALL SELECT uni_code FROM staging.stg_journals
                   UNION ALL SELECT uni_code FROM staging.stg_publications
                   UNION ALL SELECT uni_code FROM staging.stg_paper_authors
                   UNION ALL SELECT uni_code FROM staging.stg_facility_types
                   UNION ALL SELECT uni_code FROM staging.stg_facilities
                   UNION ALL SELECT uni_code FROM staging.stg_hostel_occupancy
                   UNION ALL SELECT uni_code FROM staging.stg_employers
                   UNION ALL SELECT uni_code FROM staging.stg_graduates
                   UNION ALL SELECT uni_code FROM staging.stg_employment_survey
                   UNION ALL SELECT uni_code FROM staging.stg_university_metadata
               ) source_rows
               WHERE nullif(btrim(uni_code), '') IS NOT NULL
           ) source_codes
           LEFT JOIN dw.dim_university u USING (uni_code)
           WHERE u.uni_code IS NULL)
    UNION ALL
    SELECT 'C02', 'dim_program natural keys are unique and BS-CS alias is excluded',
           (SELECT count(*) FROM dw.dim_program WHERE is_current)
           - (SELECT count(DISTINCT program_code) FROM dw.dim_program WHERE is_current)
           + (SELECT count(*) FROM dw.dim_program
              WHERE is_current AND program_code = 'BS-CS')
    UNION ALL
    SELECT 'C03', 'dim_student matches distinct source student keys',
           ABS((SELECT count(*) FROM dw.dim_student WHERE is_current)
               - (SELECT count(DISTINCT student_id) FROM (
                   SELECT student_id FROM clean.enrollments
                   UNION ALL SELECT student_id FROM clean.exam_marks
                   UNION ALL SELECT student_id FROM clean.fee_challans
                   UNION ALL SELECT student_id FROM clean.scholarship_awards
                   UNION ALL SELECT student_id FROM clean.graduates
                   UNION ALL SELECT student_id FROM clean.employment_survey
               ) source_students))
    UNION ALL
    SELECT 'C04', 'dim_faculty matches distinct clean faculty keys',
           ABS((SELECT count(*) FROM dw.dim_faculty WHERE is_current)
               - (SELECT count(DISTINCT faculty_id) FROM clean.faculty))
    UNION ALL
    SELECT 'C05', 'fact_admission reconciles to cleaned applications',
           ABS((SELECT count(*) FROM dw.fact_admission)
               - (SELECT count(*) FROM clean.applicants a
                  JOIN clean.admission_status s USING (applicant_id)
                  JOIN dw.dim_university u ON u.uni_code = a.uni_code
                  JOIN LATERAL (
                      SELECT p.program_key FROM dw.dim_program p
                      WHERE p.program_code = a.program_code
                        AND p.effective_from <= a.admission_date
                        AND (p.effective_to IS NULL OR p.effective_to >= a.admission_date)
                      ORDER BY p.effective_from DESC, p.program_key DESC
                      LIMIT 1
                  ) p ON TRUE))
    UNION ALL
    SELECT 'C06', 'fact_exam_result reconciles to clean exam rows',
           ABS((SELECT count(*) FROM dw.fact_exam_result)
               - (SELECT count(*) FROM clean.exam_marks))

    -- 3. Grain uniqueness checks
    UNION ALL
    SELECT 'U01', 'fact_exam_result grain unique (student,course,sem)',
           (SELECT count(*) FROM (
               SELECT 1 FROM dw.fact_exam_result
               GROUP BY student_key, course_key, semester_code HAVING count(*) > 1
           ) x)
    UNION ALL
    SELECT 'U02', 'fact_program_offering grain unique (uni,prog,year)',
           (SELECT count(*) FROM (
               SELECT 1 FROM dw.fact_program_offering
               GROUP BY university_key, program_key, academic_year HAVING count(*) > 1
           ) x)
    UNION ALL
    SELECT 'U03', 'fact_faculty_year grain unique (faculty,year)',
           (SELECT count(*) FROM (
               SELECT 1 FROM dw.fact_faculty_year
               GROUP BY faculty_key, academic_year HAVING count(*) > 1
           ) x)

    -- 4. Referential integrity (orphan FK checks across all facts & bridges)
    UNION ALL
    SELECT 'F01', 'fact_admission orphan keys',
           (SELECT count(*) FROM dw.fact_admission f
            LEFT JOIN dw.dim_university u ON u.university_key = f.university_key
            LEFT JOIN dw.dim_program p ON p.program_key = f.program_key
            LEFT JOIN dw.dim_date d1 ON d1.date_key = f.dob_date_key
            LEFT JOIN dw.dim_date d2 ON d2.date_key = f.admission_date_key
            WHERE u.university_key IS NULL OR p.program_key IS NULL
               OR d1.date_key IS NULL OR d2.date_key IS NULL)
    UNION ALL
    SELECT 'F02', 'fact_enrollment orphan keys',
           (SELECT count(*) FROM dw.fact_enrollment f
            LEFT JOIN dw.dim_student s ON s.student_key = f.student_key
            LEFT JOIN dw.dim_course c ON c.course_key = f.course_key
            LEFT JOIN dw.dim_faculty fa ON fa.faculty_key = f.faculty_key
            LEFT JOIN dw.dim_date d ON d.date_key = f.enroll_date_key
            WHERE s.student_key IS NULL OR c.course_key IS NULL
               OR fa.faculty_key IS NULL OR d.date_key IS NULL)
    UNION ALL
    SELECT 'F03', 'fact_exam_result orphan keys',
           (SELECT count(*) FROM dw.fact_exam_result f
            LEFT JOIN dw.dim_student s ON s.student_key = f.student_key
            LEFT JOIN dw.dim_course c ON c.course_key = f.course_key
            LEFT JOIN dw.dim_grade g ON g.grade_key = f.grade_key
            LEFT JOIN dw.dim_date d ON d.date_key = f.exam_date_key
            WHERE s.student_key IS NULL OR c.course_key IS NULL
               OR g.grade_key IS NULL OR d.date_key IS NULL)
    UNION ALL
    SELECT 'F04', 'fact_fee_payment orphan keys',
           (SELECT count(*) FROM dw.fact_fee_payment f
            LEFT JOIN dw.dim_student s ON s.student_key = f.student_key
            LEFT JOIN dw.dim_fee_type ft ON ft.fee_type_key = f.fee_type_key
            LEFT JOIN dw.dim_date d1 ON d1.date_key = f.due_date_key
            LEFT JOIN dw.dim_date d2 ON d2.date_key = f.payment_date_key
            WHERE s.student_key IS NULL OR ft.fee_type_key IS NULL
               OR d1.date_key IS NULL OR d2.date_key IS NULL)
    UNION ALL
    SELECT 'F05', 'fact_scholarship_award orphan keys',
           (SELECT count(*) FROM dw.fact_scholarship_award f
            LEFT JOIN dw.dim_student s ON s.student_key = f.student_key
            LEFT JOIN dw.dim_scholarship sp ON sp.scholarship_key = f.scholarship_key
            LEFT JOIN dw.dim_date d ON d.date_key = f.award_date_key
            WHERE s.student_key IS NULL OR sp.scholarship_key IS NULL
               OR d.date_key IS NULL)
    UNION ALL
    SELECT 'F06', 'fact_publication & bridge_paper_author orphan keys',
           (SELECT count(*) FROM dw.fact_publication f
            LEFT JOIN dw.dim_journal j ON j.journal_key = f.journal_key
            LEFT JOIN dw.dim_date d ON d.date_key = f.publication_date_key
            WHERE j.journal_key IS NULL OR d.date_key IS NULL)
           + (SELECT count(*) FROM dw.bridge_paper_author b
              LEFT JOIN dw.fact_publication fp ON fp.publication_key = b.publication_key
              LEFT JOIN dw.dim_faculty fa ON fa.faculty_key = b.faculty_key
              WHERE fp.publication_key IS NULL OR fa.faculty_key IS NULL)
    UNION ALL
    SELECT 'F07', 'fact_alumni_placement orphan keys',
           (SELECT count(*) FROM dw.fact_alumni_placement f
            LEFT JOIN dw.dim_student s ON s.student_key = f.student_key
            LEFT JOIN dw.dim_employer e ON e.employer_key = f.employer_key
            LEFT JOIN dw.dim_date d ON d.date_key = f.job_start_date_key
            WHERE s.student_key IS NULL OR e.employer_key IS NULL OR d.date_key IS NULL)

    -- 5. Key format & business rule range checks
    UNION ALL
    SELECT 'Q01', 'dim_student.student_id matches UNI-YY-NNNNN',
           (SELECT count(*) FROM dw.dim_student s
            JOIN dw.dim_university u ON u.university_key = s.university_key
            WHERE s.student_id !~ '^[A-Z]+-[0-9]{2}-[0-9]{5}$'
               OR split_part(s.student_id, '-', 1) <> u.uni_code)
    UNION ALL
    SELECT 'Q02', 'dim_faculty.faculty_id matches UNI-F-NNNN',
           (SELECT count(*) FROM dw.dim_faculty f
            JOIN dw.dim_university u ON u.university_key = f.university_key
            WHERE f.faculty_id !~ '^[A-Z]+-F-[0-9]{4}$'
               OR split_part(f.faculty_id, '-', 1) <> u.uni_code)
    UNION ALL
    SELECT 'Q03', 'Marks within valid bounds (0-30/0-50/0-20/0-100)',
           (SELECT count(*) FROM dw.fact_exam_result
            WHERE midterm_marks < 0 OR midterm_marks > 30
               OR (final_marks IS NOT NULL AND (final_marks < 0 OR final_marks > 50))
               OR assignment_marks < 0 OR assignment_marks > 20
               OR total_marks < 0 OR total_marks > 100)
    UNION ALL
    SELECT 'Q04', 'Attendance percent within 0-100',
           (SELECT count(*) FROM dw.fact_enrollment
            WHERE attendance_percent < 0 OR attendance_percent > 100)
    UNION ALL
    SELECT 'Q05', 'No unstandardized gender/status strings',
           (SELECT count(*) FROM dw.fact_admission WHERE gender NOT IN ('Male', 'Female', 'Unknown'))
           + (SELECT count(*) FROM dw.dim_faculty WHERE gender NOT IN ('Male', 'Female', 'Unknown'))
           + (SELECT count(*) FROM dw.fact_scholarship_award WHERE award_status NOT IN ('Approved', 'Pending', 'Rejected'))
           + (SELECT count(*) FROM dw.fact_alumni_placement WHERE employment_status NOT IN ('Employed', 'Unemployed'))

    -- 6. Financial reconciliation totals (clean vs dw)
    UNION ALL
    SELECT 'M01', 'Total fee amount_due matches clean vs dw',
           CASE WHEN (SELECT sum(amount_due_pkr) FROM clean.fee_challans)
                   = (SELECT sum(amount_due_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
    UNION ALL
    SELECT 'M02', 'Total fee amount_paid matches clean vs dw',
           CASE WHEN (SELECT sum(amount_paid_pkr) FROM clean.bank_payments)
                   = (SELECT sum(amount_paid_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
    UNION ALL
    SELECT 'M03', 'Total scholarship amount matches clean vs dw',
           CASE WHEN (SELECT sum(amount_awarded_pkr) FROM clean.scholarship_awards)
                   = (SELECT sum(amount_awarded_pkr) FROM dw.fact_scholarship_award) THEN 0 ELSE 1 END

)
SELECT
    test_id,
    test_name,
    CASE WHEN bad_rows = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    bad_rows
FROM tests
ORDER BY test_id;
