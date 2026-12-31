-- Team 05: Exams & Grades — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 05: Grade Scale (10 grades: A+..F)
CREATE TABLE dw.dim_grade (
    grade_key      SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    grade_code     VARCHAR(10)  NOT NULL UNIQUE,
    min_marks      SMALLINT     NOT NULL,
    max_marks      SMALLINT     NOT NULL,
    grade_points   NUMERIC(4,2) NOT NULL CHECK (grade_points BETWEEN 0 AND 4),
    result_status  VARCHAR(10)  NOT NULL CHECK (result_status IN ('PASS', 'FAIL'))
);

INSERT INTO dw.dim_grade (grade_code, min_marks, max_marks, grade_points, result_status)
SELECT grade_code, min_marks, max_marks, grade_points, result_status
FROM clean.grade_scale
ORDER BY min_marks DESC;


-- 5. Team 05: fact_exam_result (Grain: 1 row per student x course x semester)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_exam_result (
    result_key           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    result_id            VARCHAR(25)  NOT NULL UNIQUE,
    student_key          INT          NOT NULL REFERENCES dw.dim_student(student_key),
    university_key       INT          NOT NULL REFERENCES dw.dim_university(university_key),
    course_key           INT          NOT NULL REFERENCES dw.dim_course(course_key),
    program_key          INT          NOT NULL REFERENCES dw.dim_program(program_key),
    exam_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    grade_key            SMALLINT     NOT NULL REFERENCES dw.dim_grade(grade_key),
    semester_code        VARCHAR(20)  NOT NULL,
    midterm_marks        NUMERIC(5,2) NOT NULL CHECK (midterm_marks BETWEEN 0 AND 30),
    final_marks          NUMERIC(5,2) CHECK (final_marks IS NULL OR final_marks BETWEEN 0 AND 50),
    assignment_marks     NUMERIC(5,2) NOT NULL CHECK (assignment_marks BETWEEN 0 AND 20),
    total_marks          NUMERIC(5,2) NOT NULL CHECK (total_marks BETWEEN 0 AND 100),
    grade_points         NUMERIC(4,2) NOT NULL CHECK (grade_points BETWEEN 0 AND 4),
    pass_flag            SMALLINT     NOT NULL CHECK (pass_flag IN (0, 1)),
    midterm_capped_flag  BOOLEAN      NOT NULL,
    final_absent_flag    BOOLEAN      NOT NULL,
    CONSTRAINT uq_exam_grain UNIQUE (student_key, course_key, semester_code)
);

INSERT INTO dw.fact_exam_result (
    result_id, student_key, university_key, course_key, program_key,
    exam_date_key, grade_key, semester_code,
    midterm_marks, final_marks, assignment_marks, total_marks,
    grade_points, pass_flag, midterm_capped_flag, final_absent_flag
)
SELECT
    em.result_id,
    s.student_key,
    u.university_key,
    c.course_key,
    c.program_key,
    clean.to_date_key(em.exam_date),
    g.grade_key,
    em.semester_code,
    em.midterm_marks,
    em.final_marks,
    em.assignment_marks,
    em.total_marks,
    g.grade_points,
    CASE WHEN g.result_status = 'PASS' THEN 1 ELSE 0 END,
    em.midterm_capped_flag,
    em.final_absent_flag
FROM clean.exam_marks em
JOIN dw.dim_student s    ON s.student_id = em.student_id
JOIN dw.dim_university u ON u.uni_code = em.uni_code
JOIN dw.dim_course c     ON c.course_code = em.course_code
JOIN dw.dim_grade g      ON floor(em.total_marks) BETWEEN g.min_marks AND g.max_marks;

CREATE INDEX ix_fact_exam_stu    ON dw.fact_exam_result(student_key);
CREATE INDEX ix_fact_exam_uni    ON dw.fact_exam_result(university_key);
CREATE INDEX ix_fact_exam_course ON dw.fact_exam_result(course_key);
CREATE INDEX ix_fact_exam_grade  ON dw.fact_exam_result(grade_key);

-- -----------------------------------------------------------------------------
