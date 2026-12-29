-- Team 04: cleaning
DROP TABLE IF EXISTS clean_sections, clean_enrollments CASCADE;

CREATE TABLE clean_sections AS
SELECT TRIM(section_id)                 AS section_id,
       TRIM(course_code)                AS course_code,
       TRIM(course_name)                AS course_name,
       TRIM(program_code)               AS program_code,
       credit_hours::BIGINT             AS credit_hours,
       TRIM(course_type)                AS course_type,
       semester_level::BIGINT           AS semester_level,
       TRIM(faculty_id)                 AS faculty_id,
       INITCAP(TRIM(semester))          AS semester_code
FROM stg_sections;

-- One row per student, per course, per semester (lowest enrollment_id is kept)
CREATE TABLE clean_enrollments AS
SELECT DISTINCT ON (TRIM(e.student_id), s.course_code, s.semester_code)
       TRIM(e.enrollment_id)                                   AS enrollment_id,
       COALESCE(NULLIF(TRIM(e.student_id), ''), 'UNKNOWN')     AS student_id,
       COALESCE(NULLIF(s.course_code, ''), 'UNKNOWN')          AS course_code,
       COALESCE(NULLIF(s.program_code, ''), 'UNKNOWN')         AS program_code,
       COALESCE(NULLIF(s.faculty_id, ''), 'UNKNOWN')           AS faculty_id,
       COALESCE(NULLIF(SPLIT_PART(TRIM(e.student_id), '-', 1), ''), 'UNKNOWN') AS uni_code,
       CASE s.semester_code
            WHEN 'Fall2024'   THEN 20240901
            WHEN 'Spring2025' THEN 20250201
            WHEN 'Fall2025'   THEN 20250901
            WHEN 'Spring2026' THEN 20260201
            ELSE 19000101
       END::BIGINT                                             AS date_key,
       COALESCE(NULLIF(s.semester_code, ''), 'UNKNOWN')        AS semester_code,
       LEAST(GREATEST(REPLACE(TRIM(e.attendance_percent), '%', '')::NUMERIC(5,2), 0), 100) AS attendance_pct,
       COALESCE(s.credit_hours, 0)::BIGINT                     AS credit_hours
FROM stg_enrollments e
LEFT JOIN clean_sections s ON TRIM(e.section_id) = s.section_id
WHERE e.enrollment_id IS NOT NULL
ORDER BY TRIM(e.student_id), s.course_code, s.semester_code, TRIM(e.enrollment_id);
