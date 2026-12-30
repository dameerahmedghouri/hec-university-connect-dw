-- Team 04: integration (fact joined with dimension)
-- Master Integrated View (Star Schema Join for Power BI)
CREATE OR REPLACE VIEW vw_team04_integrated AS
SELECT 
    f.enrollment_id,
    f.student_id,
    f.uni_code,
    CASE f.uni_code
        WHEN 'KU'   THEN 'University of Karachi'
        WHEN 'MUET' THEN 'Mehran University of Engineering & Technology'
        WHEN 'NED'  THEN 'NED University of Engineering & Technology'
        WHEN 'NUST' THEN 'National University of Sciences & Technology'
        WHEN 'QAU'  THEN 'Quaid-i-Azam University'
        ELSE 'Unknown University'
    END AS university_name,
    f.program_code,
    f.faculty_id,
    f.date_key,
    f.semester_code,
    d.course_code,
    d.course_name,
    d.course_type,
    d.semester_level,
    f.credit_hours,
    f.attendance_pct,
    CASE 
        WHEN f.attendance_pct < 75 THEN 'Low Attendance (<75%)'
        WHEN f.attendance_pct BETWEEN 75 AND 89.99 THEN 'Moderate (75%-89%)'
        ELSE 'High Attendance (90%+)'
    END AS attendance_category,
    CASE 
        WHEN f.attendance_pct < 75 THEN 1 
        ELSE 0 
    END AS is_low_attendance
FROM fact_enrollment f
INNER JOIN dim_course d 
    ON f.course_code = d.course_code;

