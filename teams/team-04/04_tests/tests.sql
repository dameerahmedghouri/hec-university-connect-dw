-- Team 04: QA checks
-- Expected: 12, 9484, 9484, 0, 55, 100, 30145
SELECT 
    (SELECT COUNT(*) FROM dim_course) AS dim_course_rows,
    (SELECT COUNT(*) FROM fact_enrollment) AS fact_enrollment_rows,
    (SELECT COUNT(*) FROM vw_team04_integrated) AS joined_rows,
    (SELECT COUNT(*) FROM fact_enrollment f LEFT JOIN dim_course d ON f.course_code = d.course_code WHERE d.course_code IS NULL) AS orphan_rows,
    (SELECT MIN(attendance_pct) FROM fact_enrollment) AS min_attendance,
    (SELECT MAX(attendance_pct) FROM fact_enrollment) AS max_attendance,
    (SELECT SUM(credit_hours) FROM fact_enrollment) AS total_credit_hours;

-- Expected: 0 rows (one row per student, course, semester)
SELECT student_id, course_code, semester_code, COUNT(*)
FROM fact_enrollment
GROUP BY 1, 2, 3
HAVING COUNT(*) > 1;

-- Expected: 0 (every enrollment has a matching section)
SELECT COUNT(*) AS missing_sections
FROM stg_enrollments e
LEFT JOIN clean_sections s ON TRIM(e.section_id) = s.section_id
WHERE s.section_id IS NULL;
