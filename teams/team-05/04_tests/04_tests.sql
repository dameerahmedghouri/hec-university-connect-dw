-- Team 05: Exams & Grades — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T05_dim_grade_count' AS test, ABS(count(*) - 10) AS bad_rows FROM dw.dim_grade
UNION ALL
SELECT 'T05_fact_exam_count', ABS(count(*) - 9444) FROM dw.fact_exam_result
UNION ALL
SELECT 'T05_exam_grain_unique', count(*) FROM (SELECT 1 FROM dw.fact_exam_result GROUP BY student_key, course_key, semester_code HAVING count(*) > 1) x
UNION ALL
SELECT 'T05_marks_range', count(*) FROM dw.fact_exam_result WHERE midterm_marks < 0 OR midterm_marks > 30 OR (final_marks IS NOT NULL AND (final_marks < 0 OR final_marks > 50)) OR assignment_marks < 0 OR assignment_marks > 20 OR total_marks < 0 OR total_marks > 100
UNION ALL
SELECT 'T05_orphan_exam_keys', count(*) FROM dw.fact_exam_result f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_course c ON c.course_key = f.course_key LEFT JOIN dw.dim_grade g ON g.grade_key = f.grade_key WHERE s.student_key IS NULL OR c.course_key IS NULL OR g.grade_key IS NULL;

