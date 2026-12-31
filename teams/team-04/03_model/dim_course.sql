-- Team 04: dimension table
DROP TABLE IF EXISTS dim_course CASCADE;
CREATE TABLE dim_course (
    course_code     VARCHAR(20) PRIMARY KEY,
    course_name     VARCHAR(150) NOT NULL,
    program_code    VARCHAR(20) NOT NULL,
    credit_hours    BIGINT NOT NULL,
    course_type     VARCHAR(50) NOT NULL,
    semester_level  BIGINT NOT NULL
);

INSERT INTO dim_course (course_code, course_name, program_code, credit_hours, course_type, semester_level)
SELECT DISTINCT ON (course_code) course_code, course_name, program_code, credit_hours, course_type, semester_level
FROM clean_sections
WHERE course_code IS NOT NULL
ORDER BY course_code;

INSERT INTO dim_course (course_code, course_name, program_code, credit_hours, course_type, semester_level)
VALUES ('UNKNOWN', 'Unknown Course', 'UNKNOWN', 0, 'Unknown', 0);

