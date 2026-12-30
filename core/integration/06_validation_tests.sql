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
    SELECT 'R04', 'Reconcile stg_exam_marks = clean + rejected (9,444)',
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
    SELECT 'C01', 'dim_university has 5 universities',
           ABS((SELECT count(*) FROM dw.dim_university) - 5)
    UNION ALL
    SELECT 'C02', 'dim_program has 8 canonical programs (no BS-CS)',
           ABS((SELECT count(*) FROM dw.dim_program) - 8)
           + (SELECT count(*) FROM dw.dim_program WHERE program_code = 'BS-CS')
    UNION ALL
    SELECT 'C03', 'dim_student has 2,000 enrolled students',
           ABS((SELECT count(*) FROM dw.dim_student) - 2000)
    UNION ALL
    SELECT 'C04', 'dim_faculty has 150 faculty members',
           ABS((SELECT count(*) FROM dw.dim_faculty) - 150)
    UNION ALL
    SELECT 'C05', 'fact_admission has 2,600 unique applicants',
           ABS((SELECT count(*) FROM dw.fact_admission) - 2600)
    UNION ALL
    SELECT 'C06', 'fact_exam_result has 9,444 deduplicated rows',
           ABS((SELECT count(*) FROM dw.fact_exam_result) - 9444)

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

    -- 7. Analytical view smoke checks
    UNION ALL
    SELECT 'V01', 'All 6 analytical views return expected rows',
           CASE WHEN (SELECT count(*) FROM dw.v_university_executive_summary) = 5
                 AND (SELECT count(*) FROM dw.v_program_dashboard) = 150
                 AND (SELECT count(*) FROM dw.v_facility_ratios) = 160
                 AND (SELECT count(*) FROM dw.v_hostel_occupancy) = 60
                 AND (SELECT count(*) FROM dw.v_fee_collection_summary) > 0
                 AND (SELECT count(*) FROM dw.v_alumni_employment_summary) > 0
                THEN 0 ELSE 1 END
)
SELECT
    test_id,
    test_name,
    CASE WHEN bad_rows = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    bad_rows
FROM tests
ORDER BY test_id;
