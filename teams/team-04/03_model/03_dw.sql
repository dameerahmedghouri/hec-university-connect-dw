-- Team 04: Course Enrolment — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 04: Courses (11 canonical courses)
CREATE TABLE dw.dim_course (
    course_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    course_code     VARCHAR(20)  NOT NULL UNIQUE,
    course_name     VARCHAR(150) NOT NULL,
    program_key     INT          NOT NULL REFERENCES dw.dim_program(program_key),
    credit_hours    SMALLINT     NOT NULL CHECK (credit_hours > 0),
    course_type     VARCHAR(30)  NOT NULL,
    semester_level  SMALLINT     NOT NULL CHECK (semester_level > 0)
);

INSERT INTO dw.dim_course (
    course_code, course_name, program_key, credit_hours, course_type, semester_level
)
SELECT DISTINCT ON (cs.course_code)
    cs.course_code,
    cs.course_name,
    p.program_key,
    cs.credit_hours,
    cs.course_type,
    cs.semester_level
FROM clean.course_sections cs
JOIN dw.dim_program p ON p.program_code = cs.program_code
ORDER BY cs.course_code, cs.uni_code;


-- 4. Team 04: fact_enrollment (Grain: 1 row per enrollment / student x section)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_enrollment (
    enrollment_key          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    enrollment_id           VARCHAR(25)  NOT NULL UNIQUE,
    section_id              VARCHAR(25)  NOT NULL,
    student_key             INT          NOT NULL REFERENCES dw.dim_student(student_key),
    university_key          INT          NOT NULL REFERENCES dw.dim_university(university_key),
    course_key              INT          NOT NULL REFERENCES dw.dim_course(course_key),
    program_key             INT          NOT NULL REFERENCES dw.dim_program(program_key),
    faculty_key             INT          NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    enroll_date_key         INT          NOT NULL REFERENCES dw.dim_date(date_key),
    semester_code           VARCHAR(20)  NOT NULL,
    credit_hours            SMALLINT     NOT NULL CHECK (credit_hours > 0),
    attendance_percent      NUMERIC(5,2) NOT NULL CHECK (attendance_percent BETWEEN 0 AND 100),
    attendance_capped_flag  BOOLEAN      NOT NULL
);

INSERT INTO dw.fact_enrollment (
    enrollment_id, section_id, student_key, university_key, course_key,
    program_key, faculty_key, enroll_date_key, semester_code,
    credit_hours, attendance_percent, attendance_capped_flag
)
SELECT
    e.enrollment_id,
    cs.section_id,
    s.student_key,
    u.university_key,
    c.course_key,
    p.program_key,
    f.faculty_key,
    clean.to_date_key(e.enroll_date),
    cs.semester_code,
    cs.credit_hours,
    e.attendance_percent,
    e.attendance_capped_flag
FROM clean.enrollments e
JOIN clean.course_sections cs ON cs.section_id = e.section_id
JOIN dw.dim_student s         ON s.student_id = e.student_id
JOIN dw.dim_university u      ON u.uni_code = e.uni_code
JOIN dw.dim_course c          ON c.course_code = cs.course_code
JOIN dw.dim_program p         ON p.program_code = cs.program_code
JOIN dw.dim_faculty f         ON f.faculty_id = cs.faculty_id;

CREATE INDEX ix_fact_enr_stu    ON dw.fact_enrollment(student_key);
CREATE INDEX ix_fact_enr_uni    ON dw.fact_enrollment(university_key);
CREATE INDEX ix_fact_enr_course ON dw.fact_enrollment(course_key);
CREATE INDEX ix_fact_enr_fac    ON dw.fact_enrollment(faculty_key);

-- -----------------------------------------------------------------------------
