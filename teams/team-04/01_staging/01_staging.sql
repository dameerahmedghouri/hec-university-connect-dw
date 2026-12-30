-- Team 04: staging tables (raw data, as received)
DROP TABLE IF EXISTS stg_sections, stg_enrollments CASCADE;

CREATE TABLE stg_sections (
    section_id TEXT, course_code TEXT, course_name TEXT, program_code TEXT,
    credit_hours INT, course_type TEXT, semester_level INT, faculty_id TEXT, semester TEXT
);

CREATE TABLE stg_enrollments (
    enrollment_id TEXT, student_id TEXT, section_id TEXT,
    attendance_percent TEXT, enroll_date TEXT
);

