-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 05: Domain Dimensions, Fact Tables, Bridge & Analytical Views (dw)
-- =============================================================================
-- Exact official spec: 12 dimensions + 10 facts + 1 bridge = 23 base tables.
-- Persistent tables use natural/grain-key upserts for recurring loads.
--   5 shared dimensions (in 04_shared_dimensions.sql)
--   7 domain dimensions (here)
--  10 fact tables (here)
--   1 bridge table (here)
--   6 analytical views (here, incl. v_facility_ratios & v_hostel_occupancy)
-- =============================================================================

-- =============================================================================
-- PART A: 7 DOMAIN DIMENSIONS
-- =============================================================================

-- Team 04: Courses (11 canonical courses)
CREATE TABLE IF NOT EXISTS dw.dim_course (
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
ORDER BY cs.course_code, cs.uni_code
ON CONFLICT (course_code) DO UPDATE
SET course_name = EXCLUDED.course_name,
    program_key = EXCLUDED.program_key,
    credit_hours = EXCLUDED.credit_hours,
    course_type = EXCLUDED.course_type,
    semester_level = EXCLUDED.semester_level;

-- Team 05: Grade Scale (10 grades: A+..F)
CREATE TABLE IF NOT EXISTS dw.dim_grade (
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
ORDER BY min_marks DESC
ON CONFLICT (grade_code) DO UPDATE
SET min_marks = EXCLUDED.min_marks,
    max_marks = EXCLUDED.max_marks,
    grade_points = EXCLUDED.grade_points,
    result_status = EXCLUDED.result_status;

-- Team 06: Fee Types (6 types)
CREATE TABLE IF NOT EXISTS dw.dim_fee_type (
    fee_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fee_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    fee_type_name  VARCHAR(100) NOT NULL,
    fee_category   VARCHAR(50)  NOT NULL,
    is_refundable  BOOLEAN      NOT NULL
);

INSERT INTO dw.dim_fee_type (fee_type_id, fee_type_name, fee_category, is_refundable)
SELECT fee_type_id, fee_type_name, fee_category, is_refundable
FROM clean.fee_types
ORDER BY fee_type_id
ON CONFLICT (fee_type_id) DO UPDATE
SET fee_type_name = EXCLUDED.fee_type_name,
    fee_category = EXCLUDED.fee_category,
    is_refundable = EXCLUDED.is_refundable;

-- Team 07: Scholarships (8 schemes)
CREATE TABLE IF NOT EXISTS dw.dim_scholarship (
    scholarship_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    scholarship_id    VARCHAR(10)   NOT NULL UNIQUE,
    scholarship_name  VARCHAR(150)  NOT NULL,
    scholarship_type  VARCHAR(30)   NOT NULL,
    funder            VARCHAR(80)   NOT NULL,
    max_amount_pkr    NUMERIC(12,2) NOT NULL CHECK (max_amount_pkr > 0)
);

INSERT INTO dw.dim_scholarship (
    scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
)
SELECT scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
FROM clean.scholarship_programs
ORDER BY scholarship_id
ON CONFLICT (scholarship_id) DO UPDATE
SET scholarship_name = EXCLUDED.scholarship_name,
    scholarship_type = EXCLUDED.scholarship_type,
    funder = EXCLUDED.funder,
    max_amount_pkr = EXCLUDED.max_amount_pkr;

-- Team 08: Journals (10 journals)
CREATE TABLE IF NOT EXISTS dw.dim_journal (
    journal_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    journal_id    VARCHAR(10)  NOT NULL UNIQUE,
    journal_name  VARCHAR(200) NOT NULL,
    publisher     VARCHAR(120) NOT NULL,
    country       VARCHAR(60)  NOT NULL,
    quartile      VARCHAR(5)   NOT NULL CHECK (quartile IN ('Q1', 'Q2', 'Q3', 'Q4'))
);

INSERT INTO dw.dim_journal (journal_id, journal_name, publisher, country, quartile)
SELECT journal_id, journal_name, publisher, country, quartile
FROM clean.journals
ORDER BY journal_id
ON CONFLICT (journal_id) DO UPDATE
SET journal_name = EXCLUDED.journal_name,
    publisher = EXCLUDED.publisher,
    country = EXCLUDED.country,
    quartile = EXCLUDED.quartile;

-- Team 09: Facility Types (8 types)
CREATE TABLE IF NOT EXISTS dw.dim_facility_type (
    facility_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    facility_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    facility_type_name  VARCHAR(120) NOT NULL,
    facility_group      VARCHAR(40)  NOT NULL,
    unit_name           VARCHAR(30)  NOT NULL
);

INSERT INTO dw.dim_facility_type (
    facility_type_id, facility_type_name, facility_group, unit_name
)
SELECT facility_type_id, facility_type_name, facility_group, unit_name
FROM clean.facility_types
ORDER BY facility_type_id
ON CONFLICT (facility_type_id) DO UPDATE
SET facility_type_name = EXCLUDED.facility_type_name,
    facility_group = EXCLUDED.facility_group,
    unit_name = EXCLUDED.unit_name;

-- Team 10: Employers (11 employers incl. E000 Not Employed)
CREATE TABLE IF NOT EXISTS dw.dim_employer (
    employer_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id    VARCHAR(10)  NOT NULL UNIQUE,
    employer_name  VARCHAR(150) NOT NULL,
    industry       VARCHAR(80)  NOT NULL,
    city           VARCHAR(60)  NOT NULL,
    employer_size  VARCHAR(30)  NOT NULL
);

INSERT INTO dw.dim_employer (employer_id, employer_name, industry, city, employer_size)
SELECT employer_id, employer_name, industry, city, employer_size
FROM clean.employers
ORDER BY employer_id
ON CONFLICT (employer_id) DO UPDATE
SET employer_name = EXCLUDED.employer_name,
    industry = EXCLUDED.industry,
    city = EXCLUDED.city,
    employer_size = EXCLUDED.employer_size;

-- =============================================================================
-- PART B: 10 FACT TABLES + 1 BRIDGE TABLE
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Team 01: fact_admission (Grain: 1 row per applicant)
--    Stores applicant demographics directly because source APP-UNI-NNNNN IDs
--    have no cross-walk column to operational UNI-YY-NNNNN student_ids.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_admission (
    admission_key       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    applicant_id        VARCHAR(25)  NOT NULL UNIQUE,
    full_name           VARCHAR(120) NOT NULL,
    gender              VARCHAR(15)  NOT NULL,
    dob_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    home_city           VARCHAR(60)  NOT NULL,
    home_province       VARCHAR(60)  NOT NULL,
    home_area_type      VARCHAR(20)  NOT NULL,
    university_key      INT          NOT NULL REFERENCES dw.dim_university(university_key),
    program_key         INT          NOT NULL REFERENCES dw.dim_program(program_key),
    admission_date_key  INT          NOT NULL REFERENCES dw.dim_date(date_key),
    admission_status    VARCHAR(20)  NOT NULL CHECK (admission_status IN ('Admitted', 'Rejected', 'Waiting')),
    is_admitted         BOOLEAN      NOT NULL,
    merit_no            INT,
    entry_test_marks    NUMERIC(5,2) NOT NULL CHECK (entry_test_marks BETWEEN 0 AND 100)
);

INSERT INTO dw.fact_admission (
    applicant_id, full_name, gender, dob_date_key,
    home_city, home_province, home_area_type,
    university_key, program_key, admission_date_key,
    admission_status, is_admitted, merit_no, entry_test_marks
)
SELECT
    a.applicant_id,
    a.full_name,
    a.gender,
    clean.to_date_key(a.dob),
    a.home_city,
    a.home_province,
    a.home_area_type,
    u.university_key,
    p.program_key,
    clean.to_date_key(a.admission_date),
    s.status,
    (s.status = 'Admitted'),
    s.merit_no,
    a.entry_test_marks
FROM clean.applicants a
JOIN clean.admission_status s  ON s.applicant_id = a.applicant_id
JOIN dw.dim_university u       ON u.uni_code = a.uni_code
JOIN dw.dim_program p          ON p.program_code = a.program_code
ON CONFLICT (applicant_id) DO UPDATE
SET full_name = EXCLUDED.full_name,
    gender = EXCLUDED.gender,
    dob_date_key = EXCLUDED.dob_date_key,
    home_city = EXCLUDED.home_city,
    home_province = EXCLUDED.home_province,
    home_area_type = EXCLUDED.home_area_type,
    university_key = EXCLUDED.university_key,
    program_key = EXCLUDED.program_key,
    admission_date_key = EXCLUDED.admission_date_key,
    admission_status = EXCLUDED.admission_status,
    is_admitted = EXCLUDED.is_admitted,
    merit_no = EXCLUDED.merit_no,
    entry_test_marks = EXCLUDED.entry_test_marks;

CREATE INDEX IF NOT EXISTS ix_fact_adm_uni  ON dw.fact_admission(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_adm_prog ON dw.fact_admission(program_key);
CREATE INDEX IF NOT EXISTS ix_fact_adm_date ON dw.fact_admission(admission_date_key);

-- -----------------------------------------------------------------------------
-- 2. Team 02: fact_program_offering (Grain: 1 row per university x program x year)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_program_offering (
    offering_key     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    university_key   INT      NOT NULL REFERENCES dw.dim_university(university_key),
    program_key      INT      NOT NULL REFERENCES dw.dim_program(program_key),
    academic_year    SMALLINT NOT NULL,
    seats            INT      NOT NULL CHECK (seats >= 0),
    enrolled_count   INT      NOT NULL CHECK (enrolled_count >= 0),
    courses_offered  INT      NOT NULL CHECK (courses_offered >= 0),
    CONSTRAINT uq_program_offering UNIQUE (university_key, program_key, academic_year)
);

INSERT INTO dw.fact_program_offering (
    university_key, program_key, academic_year, seats, enrolled_count, courses_offered
)
SELECT
    u.university_key,
    p.program_key,
    up.year,
    up.seats,
    up.enrolled_count,
    up.courses_offered
FROM clean.university_programs up
JOIN dw.dim_university u ON u.uni_code = up.uni_code
JOIN dw.dim_program p    ON p.program_code = up.program_code
ON CONFLICT (university_key, program_key, academic_year) DO UPDATE
SET seats = EXCLUDED.seats,
    enrolled_count = EXCLUDED.enrolled_count,
    courses_offered = EXCLUDED.courses_offered;

CREATE INDEX IF NOT EXISTS ix_fact_po_uni  ON dw.fact_program_offering(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_po_prog ON dw.fact_program_offering(program_key);

-- -----------------------------------------------------------------------------
-- 3. Team 03: fact_faculty_year (Grain: 1 row per faculty x year)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_faculty_year (
    faculty_year_key  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faculty_year_id   VARCHAR(25)   NOT NULL UNIQUE,
    faculty_key       INT           NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    university_key    INT           NOT NULL REFERENCES dw.dim_university(university_key),
    academic_year     SMALLINT      NOT NULL,
    salary_pkr        NUMERIC(12,2) NOT NULL CHECK (salary_pkr >= 0),
    courses_taught    SMALLINT      NOT NULL CHECK (courses_taught >= 0),
    years_experience  SMALLINT      NOT NULL CHECK (years_experience >= 0),
    CONSTRAINT uq_faculty_year UNIQUE (faculty_key, academic_year)
);

INSERT INTO dw.fact_faculty_year (
    faculty_year_id, faculty_key, university_key, academic_year,
    salary_pkr, courses_taught, years_experience
)
SELECT
    fy.faculty_year_id,
    f.faculty_key,
    u.university_key,
    fy.year,
    fy.salary_pkr,
    fy.courses_taught,
    fy.years_experience
FROM clean.faculty_yearly fy
JOIN dw.dim_faculty f    ON f.faculty_id = fy.faculty_id
JOIN dw.dim_university u ON u.uni_code = fy.uni_code
ON CONFLICT (faculty_year_id) DO UPDATE
SET faculty_key = EXCLUDED.faculty_key,
    university_key = EXCLUDED.university_key,
    academic_year = EXCLUDED.academic_year,
    salary_pkr = EXCLUDED.salary_pkr,
    courses_taught = EXCLUDED.courses_taught,
    years_experience = EXCLUDED.years_experience;

CREATE INDEX IF NOT EXISTS ix_fact_fy_uni ON dw.fact_faculty_year(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_fy_fac ON dw.fact_faculty_year(faculty_key);

-- -----------------------------------------------------------------------------
-- 4. Team 04: fact_enrollment (Grain: 1 row per enrollment / student x section)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_enrollment (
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
JOIN dw.dim_faculty f         ON f.faculty_id = cs.faculty_id
ON CONFLICT (enrollment_id) DO UPDATE
SET section_id = EXCLUDED.section_id,
    student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    course_key = EXCLUDED.course_key,
    program_key = EXCLUDED.program_key,
    faculty_key = EXCLUDED.faculty_key,
    enroll_date_key = EXCLUDED.enroll_date_key,
    semester_code = EXCLUDED.semester_code,
    credit_hours = EXCLUDED.credit_hours,
    attendance_percent = EXCLUDED.attendance_percent,
    attendance_capped_flag = EXCLUDED.attendance_capped_flag;

CREATE INDEX IF NOT EXISTS ix_fact_enr_stu    ON dw.fact_enrollment(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_uni    ON dw.fact_enrollment(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_course ON dw.fact_enrollment(course_key);
CREATE INDEX IF NOT EXISTS ix_fact_enr_fac    ON dw.fact_enrollment(faculty_key);

-- -----------------------------------------------------------------------------
-- 5. Team 05: fact_exam_result (Grain: 1 row per student x course x semester)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_exam_result (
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
JOIN dw.dim_grade g      ON floor(em.total_marks) BETWEEN g.min_marks AND g.max_marks
ON CONFLICT (student_key, course_key, semester_code) DO UPDATE
SET result_id = EXCLUDED.result_id,
    university_key = EXCLUDED.university_key,
    program_key = EXCLUDED.program_key,
    exam_date_key = EXCLUDED.exam_date_key,
    grade_key = EXCLUDED.grade_key,
    midterm_marks = EXCLUDED.midterm_marks,
    final_marks = EXCLUDED.final_marks,
    assignment_marks = EXCLUDED.assignment_marks,
    total_marks = EXCLUDED.total_marks,
    grade_points = EXCLUDED.grade_points,
    pass_flag = EXCLUDED.pass_flag,
    midterm_capped_flag = EXCLUDED.midterm_capped_flag,
    final_absent_flag = EXCLUDED.final_absent_flag;

CREATE INDEX IF NOT EXISTS ix_fact_exam_stu    ON dw.fact_exam_result(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_uni    ON dw.fact_exam_result(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_course ON dw.fact_exam_result(course_key);
CREATE INDEX IF NOT EXISTS ix_fact_exam_grade  ON dw.fact_exam_result(grade_key);

-- -----------------------------------------------------------------------------
-- 6. Team 06: fact_fee_payment (Grain: 1 row per fee challan)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_fee_payment (
    fee_payment_key   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    challan_no        VARCHAR(25)   NOT NULL UNIQUE,
    payment_id        VARCHAR(25),
    student_key       INT           NOT NULL REFERENCES dw.dim_student(student_key),
    university_key    INT           NOT NULL REFERENCES dw.dim_university(university_key),
    fee_type_key      SMALLINT      NOT NULL REFERENCES dw.dim_fee_type(fee_type_key),
    due_date_key      INT           NOT NULL REFERENCES dw.dim_date(date_key),
    payment_date_key  INT           NOT NULL REFERENCES dw.dim_date(date_key),
    semester_code     VARCHAR(20)   NOT NULL,
    bank_name         VARCHAR(60)   NOT NULL,
    is_paid           BOOLEAN       NOT NULL,
    amount_due_pkr    NUMERIC(12,2) NOT NULL CHECK (amount_due_pkr >= 0),
    amount_paid_pkr   NUMERIC(12,2) NOT NULL CHECK (amount_paid_pkr >= 0),
    outstanding_pkr   NUMERIC(12,2) NOT NULL CHECK (outstanding_pkr >= 0)
);

INSERT INTO dw.fact_fee_payment (
    challan_no, payment_id, student_key, university_key, fee_type_key,
    due_date_key, payment_date_key, semester_code, bank_name, is_paid,
    amount_due_pkr, amount_paid_pkr, outstanding_pkr
)
SELECT
    fc.challan_no,
    bp.payment_id,
    s.student_key,
    u.university_key,
    ft.fee_type_key,
    clean.to_date_key(fc.due_date),
    clean.to_date_key(bp.payment_date),
    fc.semester_code,
    COALESCE(bp.bank_name, 'Unpaid'),
    (bp.payment_id IS NOT NULL),
    fc.amount_due_pkr,
    COALESCE(bp.amount_paid_pkr, 0),
    GREATEST(fc.amount_due_pkr - COALESCE(bp.amount_paid_pkr, 0), 0)
FROM clean.fee_challans fc
LEFT JOIN clean.bank_payments bp ON bp.challan_no = fc.challan_no
JOIN dw.dim_student s            ON s.student_id = fc.student_id
JOIN dw.dim_university u         ON u.uni_code = fc.uni_code
JOIN dw.dim_fee_type ft          ON ft.fee_type_id = fc.fee_type_id
ON CONFLICT (challan_no) DO UPDATE
SET payment_id = EXCLUDED.payment_id,
    student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    fee_type_key = EXCLUDED.fee_type_key,
    due_date_key = EXCLUDED.due_date_key,
    payment_date_key = EXCLUDED.payment_date_key,
    semester_code = EXCLUDED.semester_code,
    bank_name = EXCLUDED.bank_name,
    is_paid = EXCLUDED.is_paid,
    amount_due_pkr = EXCLUDED.amount_due_pkr,
    amount_paid_pkr = EXCLUDED.amount_paid_pkr,
    outstanding_pkr = EXCLUDED.outstanding_pkr;

CREATE INDEX IF NOT EXISTS ix_fact_fee_stu ON dw.fact_fee_payment(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_uni ON dw.fact_fee_payment(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_fee_ft  ON dw.fact_fee_payment(fee_type_key);

-- -----------------------------------------------------------------------------
-- 7. Team 07: fact_scholarship_award (Grain: 1 row per scholarship award)
--    award_status stored as degenerate dimension (no extra dim_award_status).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_scholarship_award (
    award_key            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    award_id             VARCHAR(25)   NOT NULL UNIQUE,
    student_key          INT           NOT NULL REFERENCES dw.dim_student(student_key),
    university_key       INT           NOT NULL REFERENCES dw.dim_university(university_key),
    scholarship_key      INT           NOT NULL REFERENCES dw.dim_scholarship(scholarship_key),
    award_date_key       INT           NOT NULL REFERENCES dw.dim_date(date_key),
    award_status         VARCHAR(20)   NOT NULL CHECK (award_status IN ('Approved', 'Pending', 'Rejected')),
    is_final_decision    BOOLEAN       NOT NULL,
    amount_awarded_pkr   NUMERIC(12,2) NOT NULL CHECK (amount_awarded_pkr >= 0),
    exceeds_program_max  BOOLEAN       NOT NULL
);

INSERT INTO dw.fact_scholarship_award (
    award_id, student_key, university_key, scholarship_key,
    award_date_key, award_status, is_final_decision, amount_awarded_pkr, exceeds_program_max
)
SELECT
    sa.award_id,
    s.student_key,
    u.university_key,
    sp.scholarship_key,
    clean.to_date_key(sa.award_date),
    sa.status_name,
    (sa.status_name IN ('Approved', 'Rejected')),
    sa.amount_awarded_pkr,
    (sa.amount_awarded_pkr > sp.max_amount_pkr)
FROM clean.scholarship_awards sa
JOIN dw.dim_student s      ON s.student_id = sa.student_id
JOIN dw.dim_university u   ON u.uni_code = sa.uni_code
JOIN dw.dim_scholarship sp ON sp.scholarship_id = sa.scholarship_id
ON CONFLICT (award_id) DO UPDATE
SET student_key = EXCLUDED.student_key,
    university_key = EXCLUDED.university_key,
    scholarship_key = EXCLUDED.scholarship_key,
    award_date_key = EXCLUDED.award_date_key,
    award_status = EXCLUDED.award_status,
    is_final_decision = EXCLUDED.is_final_decision,
    amount_awarded_pkr = EXCLUDED.amount_awarded_pkr,
    exceeds_program_max = EXCLUDED.exceeds_program_max;

CREATE INDEX IF NOT EXISTS ix_fact_sch_stu ON dw.fact_scholarship_award(student_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_uni ON dw.fact_scholarship_award(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_prg ON dw.fact_scholarship_award(scholarship_key);
CREATE INDEX IF NOT EXISTS ix_fact_sch_dt  ON dw.fact_scholarship_award(award_date_key);

-- -----------------------------------------------------------------------------
-- 8. Team 08: fact_publication & bridge_paper_author
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_publication (
    publication_key             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    paper_id                    VARCHAR(25)  NOT NULL UNIQUE,
    university_key              INT          NOT NULL REFERENCES dw.dim_university(university_key),
    journal_key                 INT          NOT NULL REFERENCES dw.dim_journal(journal_key),
    publication_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    paper_title                 TEXT         NOT NULL,
    citations_count             INT          NOT NULL CHECK (citations_count >= 0),
    impact_factor               NUMERIC(6,3),
    missing_impact_factor_flag  BOOLEAN      NOT NULL,
    author_count                SMALLINT     NOT NULL CHECK (author_count > 0)
);

INSERT INTO dw.fact_publication (
    paper_id, university_key, journal_key, publication_date_key,
    paper_title, citations_count, impact_factor, missing_impact_factor_flag, author_count
)
SELECT
    pub.paper_id,
    u.university_key,
    j.journal_key,
    clean.to_date_key(pub.publication_date),
    pub.paper_title,
    pub.citations_count,
    pub.impact_factor,
    pub.missing_impact_factor_flag,
    pub.author_count
FROM clean.publications pub
JOIN dw.dim_university u ON u.uni_code = pub.uni_code
JOIN dw.dim_journal j    ON j.journal_id = pub.journal_id
ON CONFLICT (paper_id) DO UPDATE
SET university_key = EXCLUDED.university_key,
    journal_key = EXCLUDED.journal_key,
    publication_date_key = EXCLUDED.publication_date_key,
    paper_title = EXCLUDED.paper_title,
    citations_count = EXCLUDED.citations_count,
    impact_factor = EXCLUDED.impact_factor,
    missing_impact_factor_flag = EXCLUDED.missing_impact_factor_flag,
    author_count = EXCLUDED.author_count;

CREATE INDEX IF NOT EXISTS ix_fact_pub_uni ON dw.fact_publication(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_pub_jrn ON dw.fact_publication(journal_key);

-- 1 Bridge Table: M:N publications <-> faculty
CREATE TABLE IF NOT EXISTS dw.bridge_paper_author (
    publication_key  BIGINT   NOT NULL REFERENCES dw.fact_publication(publication_key),
    faculty_key      INT      NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    author_order     SMALLINT NOT NULL CHECK (author_order > 0),
    PRIMARY KEY (publication_key, faculty_key)
);

INSERT INTO dw.bridge_paper_author (publication_key, faculty_key, author_order)
SELECT
    fp.publication_key,
    f.faculty_key,
    pa.author_order
FROM clean.paper_authors pa
JOIN dw.fact_publication fp ON fp.paper_id = pa.paper_id
JOIN dw.dim_faculty f       ON f.faculty_id = pa.faculty_id
ON CONFLICT (publication_key, faculty_key) DO UPDATE
SET author_order = EXCLUDED.author_order;

-- -----------------------------------------------------------------------------
-- 9. Team 09: fact_facility_snapshot (hostel detail exposed as v_hostel_occupancy)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_facility_snapshot (
    snapshot_key       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    snapshot_id        VARCHAR(25) NOT NULL UNIQUE,
    university_key     INT         NOT NULL REFERENCES dw.dim_university(university_key),
    facility_type_key  SMALLINT    NOT NULL REFERENCES dw.dim_facility_type(facility_type_key),
    snapshot_year      SMALLINT    NOT NULL,
    units_available    INT         NOT NULL CHECK (units_available >= 0),
    capacity           INT         NOT NULL CHECK (capacity >= 0),
    occupied           INT         NOT NULL CHECK (occupied >= 0),
    CONSTRAINT uq_facility_snapshot UNIQUE (university_key, facility_type_key, snapshot_year)
);

INSERT INTO dw.fact_facility_snapshot (
    snapshot_id, university_key, facility_type_key, snapshot_year,
    units_available, capacity, occupied
)
SELECT
    f.snapshot_id,
    u.university_key,
    ft.facility_type_key,
    f.year,
    f.units_available,
    f.capacity,
    f.occupied
FROM clean.facilities f
JOIN dw.dim_university u     ON u.uni_code = f.uni_code
JOIN dw.dim_facility_type ft ON ft.facility_type_id = f.facility_type_id
ON CONFLICT (university_key, facility_type_key, snapshot_year) DO UPDATE
SET snapshot_id = EXCLUDED.snapshot_id,
    units_available = EXCLUDED.units_available,
    capacity = EXCLUDED.capacity,
    occupied = EXCLUDED.occupied;

-- -----------------------------------------------------------------------------
-- 10. Team 10: fact_alumni_placement (Grain: 1 row per graduate survey response)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dw.fact_alumni_placement (
    placement_key      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    placement_id       VARCHAR(25)   NOT NULL UNIQUE,
    student_key        INT           NOT NULL UNIQUE REFERENCES dw.dim_student(student_key),
    university_key     INT           NOT NULL REFERENCES dw.dim_university(university_key),
    employer_key       INT           NOT NULL REFERENCES dw.dim_employer(employer_key),
    job_start_date_key INT           NOT NULL REFERENCES dw.dim_date(date_key),
    graduation_year    SMALLINT      NOT NULL,
    final_cgpa         NUMERIC(4,2)  NOT NULL CHECK (final_cgpa BETWEEN 0 AND 4),
    employment_status  VARCHAR(20)   NOT NULL CHECK (employment_status IN ('Employed', 'Unemployed')),
    is_employed        BOOLEAN       NOT NULL,
    start_salary_pkr   NUMERIC(12,2) NOT NULL CHECK (start_salary_pkr >= 0),
    months_to_job      SMALLINT      NOT NULL CHECK (months_to_job >= 0)
);

INSERT INTO dw.fact_alumni_placement (
    placement_id, student_key, university_key, employer_key, job_start_date_key,
    graduation_year, final_cgpa, employment_status, is_employed,
    start_salary_pkr, months_to_job
)
SELECT
    es.placement_id,
    s.student_key,
    u.university_key,
    e.employer_key,
    clean.to_date_key(es.job_start_date),
    g.graduation_year,
    g.final_cgpa,
    es.employment_status,
    (es.employment_status = 'Employed'),
    es.start_salary_pkr,
    es.months_to_job
FROM clean.employment_survey es
JOIN clean.graduates g   ON g.student_id = es.student_id
JOIN dw.dim_student s    ON s.student_id = es.student_id
JOIN dw.dim_university u ON u.uni_code = es.uni_code
JOIN dw.dim_employer e   ON e.employer_id = es.employer_id
ON CONFLICT (student_key) DO UPDATE
SET placement_id = EXCLUDED.placement_id,
    university_key = EXCLUDED.university_key,
    employer_key = EXCLUDED.employer_key,
    job_start_date_key = EXCLUDED.job_start_date_key,
    graduation_year = EXCLUDED.graduation_year,
    final_cgpa = EXCLUDED.final_cgpa,
    employment_status = EXCLUDED.employment_status,
    is_employed = EXCLUDED.is_employed,
    start_salary_pkr = EXCLUDED.start_salary_pkr,
    months_to_job = EXCLUDED.months_to_job;

CREATE INDEX IF NOT EXISTS ix_fact_alum_uni ON dw.fact_alumni_placement(university_key);
CREATE INDEX IF NOT EXISTS ix_fact_alum_emp ON dw.fact_alumni_placement(employer_key);

-- =============================================================================
-- PART C: ANALYTICAL VIEWS
-- =============================================================================

-- Team 02 dashboard view
CREATE VIEW dw.v_program_dashboard AS
SELECT
    u.uni_code,
    u.university_name,
    p.program_code,
    p.program_name,
    p.department,
    p.degree_level,
    f.academic_year,
    f.seats,
    f.enrolled_count,
    f.courses_offered,
    ROUND(100.0 * f.enrolled_count / NULLIF(f.seats, 0), 2) AS seat_fill_pct
FROM dw.fact_program_offering f
JOIN dw.dim_university u ON u.university_key = f.university_key
JOIN dw.dim_program p    ON p.program_key = f.program_key;

-- Team 06 fee collection summary view
CREATE VIEW dw.v_fee_collection_summary AS
SELECT
    u.uni_code,
    u.university_name,
    ft.fee_type_name,
    ft.fee_category,
    f.semester_code,
    COUNT(*)                                                                  AS total_challans,
    COUNT(*) FILTER (WHERE f.is_paid)                                         AS paid_challans,
    SUM(f.amount_due_pkr)                                                     AS total_billed_pkr,
    SUM(f.amount_paid_pkr)                                                    AS total_collected_pkr,
    SUM(f.outstanding_pkr)                                                    AS total_outstanding_pkr,
    ROUND(100.0 * SUM(f.amount_paid_pkr) / NULLIF(SUM(f.amount_due_pkr), 0), 2) AS collection_rate_pct
FROM dw.fact_fee_payment f
JOIN dw.dim_university u ON u.university_key = f.university_key
JOIN dw.dim_fee_type ft  ON ft.fee_type_key = f.fee_type_key
GROUP BY u.uni_code, u.university_name, ft.fee_type_name, ft.fee_category, f.semester_code;

-- Team 09 facility ratios view (official spec deliverable)
CREATE VIEW dw.v_facility_ratios AS
SELECT
    u.uni_code,
    u.university_name,
    ft.facility_type_id,
    ft.facility_type_name,
    ft.facility_group,
    ft.unit_name,
    f.snapshot_year,
    f.units_available,
    f.capacity,
    f.occupied,
    ROUND(100.0 * f.occupied / NULLIF(f.capacity, 0), 2) AS utilization_pct,
    ROUND(f.capacity::numeric / NULLIF(f.units_available, 0), 2) AS capacity_per_unit
FROM dw.fact_facility_snapshot f
JOIN dw.dim_university u     ON u.university_key = f.university_key
JOIN dw.dim_facility_type ft ON ft.facility_type_key = f.facility_type_key;

-- Team 09 hostel occupancy view (keeps 23 base tables exact while preserving hostel data)
CREATE VIEW dw.v_hostel_occupancy AS
SELECT
    u.uni_code,
    u.university_name,
    h.year AS snapshot_year,
    h.hostel_name,
    h.rooms,
    h.capacity,
    h.students_living,
    ROUND(100.0 * h.students_living / NULLIF(h.capacity, 0), 2) AS occupancy_pct
FROM clean.hostel_occupancy h
JOIN dw.dim_university u ON u.uni_code = h.uni_code;

-- Team 10 alumni employment summary view
CREATE VIEW dw.v_alumni_employment_summary AS
SELECT
    u.uni_code,
    u.university_name,
    f.graduation_year,
    COUNT(*)                                                                  AS total_graduates,
    COUNT(*) FILTER (WHERE f.is_employed)                                     AS employed_graduates,
    ROUND(100.0 * COUNT(*) FILTER (WHERE f.is_employed) / NULLIF(COUNT(*), 0), 2) AS employment_rate_pct,
    ROUND(AVG(f.final_cgpa), 2)                                               AS avg_cgpa,
    ROUND(AVG(f.start_salary_pkr) FILTER (WHERE f.is_employed), 2)            AS avg_start_salary_pkr,
    ROUND(AVG(f.months_to_job) FILTER (WHERE f.is_employed), 2)               AS avg_months_to_job
FROM dw.fact_alumni_placement f
JOIN dw.dim_university u ON u.university_key = f.university_key
GROUP BY u.uni_code, u.university_name, f.graduation_year;

-- Cross-domain HEC executive scorecard view
CREATE VIEW dw.v_university_executive_summary AS
SELECT
    u.uni_code,
    u.university_name,
    u.city,
    u.province,
    (SELECT COUNT(*) FROM dw.fact_admission fa WHERE fa.university_key = u.university_key) AS total_applicants,
    (SELECT COUNT(*) FROM dw.fact_admission fa WHERE fa.university_key = u.university_key AND fa.is_admitted) AS total_admitted,
    (SELECT COUNT(*) FROM dw.dim_student s WHERE s.university_key = u.university_key) AS active_students,
    (SELECT COUNT(*) FROM dw.dim_faculty f WHERE f.university_key = u.university_key) AS total_faculty,
    (SELECT COUNT(*) FROM dw.fact_publication p WHERE p.university_key = u.university_key) AS total_publications,
    (SELECT COALESCE(SUM(p.citations_count), 0) FROM dw.fact_publication p WHERE p.university_key = u.university_key) AS total_citations,
    (SELECT ROUND(AVG(e.attendance_percent), 2) FROM dw.fact_enrollment e WHERE e.university_key = u.university_key) AS avg_attendance_pct,
    (SELECT ROUND(100.0 * SUM(fe.pass_flag) / NULLIF(COUNT(*), 0), 2) FROM dw.fact_exam_result fe WHERE fe.university_key = u.university_key) AS exam_pass_rate_pct,
    (SELECT ROUND(100.0 * SUM(fp.amount_paid_pkr) / NULLIF(SUM(fp.amount_due_pkr), 0), 2) FROM dw.fact_fee_payment fp WHERE fp.university_key = u.university_key) AS fee_collection_rate_pct,
    (SELECT COALESCE(SUM(sa.amount_awarded_pkr), 0)
       FROM dw.fact_scholarship_award sa
      WHERE sa.university_key = u.university_key AND sa.award_status = 'Approved') AS approved_scholarships_pkr,
    (SELECT ROUND(100.0 * COUNT(*) FILTER (WHERE ap.is_employed) / NULLIF(COUNT(*), 0), 2)
       FROM dw.fact_alumni_placement ap WHERE ap.university_key = u.university_key) AS alumni_employment_rate_pct
FROM dw.dim_university u
ORDER BY u.uni_code;
