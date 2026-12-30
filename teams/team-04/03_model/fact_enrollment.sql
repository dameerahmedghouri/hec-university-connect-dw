-- Team 04: fact table
DROP TABLE IF EXISTS fact_enrollment CASCADE;
CREATE TABLE fact_enrollment (
    enrollment_id   VARCHAR(30) PRIMARY KEY,
    student_id      VARCHAR(30) NOT NULL,
    course_code     VARCHAR(20) NOT NULL REFERENCES dim_course(course_code),
    program_code    VARCHAR(20) NOT NULL,
    faculty_id      VARCHAR(30) NOT NULL,
    uni_code        VARCHAR(20) NOT NULL,
    date_key        BIGINT NOT NULL,
    semester_code   VARCHAR(20) NOT NULL,
    attendance_pct  NUMERIC(5, 2) NOT NULL CHECK (attendance_pct >= 0 AND attendance_pct <= 100),
    credit_hours    BIGINT NOT NULL
);

INSERT INTO fact_enrollment
SELECT enrollment_id, student_id, course_code, program_code, faculty_id, uni_code,
       date_key, semester_code, attendance_pct, credit_hours
FROM clean_enrollments;

