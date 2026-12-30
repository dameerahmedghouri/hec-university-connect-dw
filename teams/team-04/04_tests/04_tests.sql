-- Team 04: Course Enrolment — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T04_dim_course_key_unique' AS test,
       count(*) - count(DISTINCT course_code) AS bad_rows FROM dw.dim_course
UNION ALL
SELECT 'T04_fact_enrollment_source_match',
       ABS((SELECT count(*) FROM dw.fact_enrollment)
           - (SELECT count(*) FROM clean.enrollments))
UNION ALL
SELECT 'T04_attendance_range', count(*) FROM dw.fact_enrollment WHERE attendance_percent < 0 OR attendance_percent > 100
UNION ALL
SELECT 'T04_orphan_enrollment_keys', count(*) FROM dw.fact_enrollment f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_course c ON c.course_key = f.course_key LEFT JOIN dw.dim_faculty fa ON fa.faculty_key = f.faculty_key LEFT JOIN dw.dim_date d ON d.date_key = f.enroll_date_key WHERE s.student_key IS NULL OR c.course_key IS NULL OR fa.faculty_key IS NULL OR d.date_key IS NULL;

