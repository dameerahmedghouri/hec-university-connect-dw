-- =============================================================================
-- HEC University Connect Data Warehouse (Neon / PostgreSQL 18)
-- Step 01: Create Medallion Schemas (staging -> clean -> dw) & Raw Staging DDL
-- =============================================================================
-- All raw columns are stored as TEXT to preserve source fidelity (pure ELT).
-- Metadata columns (uni_code, source_file, loaded_at) provide full lineage.
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS clean;
CREATE SCHEMA IF NOT EXISTS dw;

CREATE TABLE IF NOT EXISTS staging.etl_file_manifest (
    source_file TEXT PRIMARY KEY,
    content_sha256 TEXT NOT NULL,
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_university_metadata (
    uni_code TEXT NOT NULL,
    source_file TEXT NOT NULL,
    university_name TEXT,
    city TEXT,
    province TEXT,
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 01: Students & Admissions
CREATE TABLE IF NOT EXISTS staging.stg_applicants (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    applicant_id      TEXT,
    name              TEXT,
    gender            TEXT,
    dob               TEXT,
    home_city         TEXT,
    home_province     TEXT,
    home_area_type    TEXT,
    program_code      TEXT,
    entry_test_marks  TEXT,
    admission_date    TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_admission_status (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    applicant_id  TEXT,
    status        TEXT,
    merit_no      TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 02: Academic Programs
CREATE TABLE IF NOT EXISTS staging.stg_programs (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    program_code        TEXT,
    program_name        TEXT,
    department          TEXT,
    school_name         TEXT,
    degree_level        TEXT,
    duration_years      TEXT,
    total_credit_hours  TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_university_programs (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    program_code     TEXT,
    year             TEXT,
    seats            TEXT,
    enrolled_count   TEXT,
    courses_offered  TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 03: Faculty Directory
CREATE TABLE IF NOT EXISTS staging.stg_faculty (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    faculty_id      TEXT,
    name            TEXT,
    gender          TEXT,
    highest_degree  TEXT,
    designation     TEXT,
    department      TEXT,
    joining_date    TEXT,
    current_salary  TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_faculty_yearly (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    faculty_year_id   TEXT,
    faculty_id        TEXT,
    year              TEXT,
    salary_pkr        TEXT,
    courses_taught    TEXT,
    years_experience  TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 04: Course Enrolment
CREATE TABLE IF NOT EXISTS staging.stg_course_sections (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    section_id      TEXT,
    course_code     TEXT,
    course_name     TEXT,
    program_code    TEXT,
    credit_hours    TEXT,
    course_type     TEXT,
    semester_level  TEXT,
    faculty_id      TEXT,
    semester        TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_enrollments (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    enrollment_id       TEXT,
    student_id          TEXT,
    section_id          TEXT,
    attendance_percent  TEXT,
    enroll_date         TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 05: Exams & Grades
CREATE TABLE IF NOT EXISTS staging.stg_exam_marks (
    uni_code     TEXT NOT NULL,
    source_file  TEXT NOT NULL,
    result_id    TEXT,
    student_id   TEXT,
    course_code  TEXT,
    semester     TEXT,
    exam_date    TEXT,
    midterm      TEXT,
    final        TEXT,
    assignment   TEXT,
    loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_grade_scale (
    uni_code       TEXT NOT NULL,
    source_file    TEXT NOT NULL,
    grade_code     TEXT,
    min_marks      TEXT,
    max_marks      TEXT,
    grade_points   TEXT,
    result_status  TEXT,
    loaded_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 06: Tuition Fees
CREATE TABLE IF NOT EXISTS staging.stg_fee_types (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    fee_type_id         TEXT,
    fee_type_name       TEXT,
    fee_category        TEXT,
    is_refundable_flag  TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_fee_challans (
    uni_code     TEXT NOT NULL,
    source_file  TEXT NOT NULL,
    challan_no   TEXT,
    student_id   TEXT,
    fee_type_id  TEXT,
    amount_due   TEXT,
    due_date     TEXT,
    semester     TEXT,
    loaded_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_bank_payments (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    payment_id    TEXT,
    challan_no    TEXT,
    amount_paid   TEXT,
    payment_date  TEXT,
    bank          TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 07: Scholarships
CREATE TABLE IF NOT EXISTS staging.stg_scholarship_programs (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    scholarship_id    TEXT,
    scholarship_name  TEXT,
    scholarship_type  TEXT,
    funder            TEXT,
    max_amount_pkr    TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_scholarship_awards (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    award_id        TEXT,
    student_id      TEXT,
    scholarship_id  TEXT,
    amount_awarded  TEXT,
    award_date      TEXT,
    status          TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 08: Research & Publications
CREATE TABLE IF NOT EXISTS staging.stg_journals (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    journal_id    TEXT,
    journal_name  TEXT,
    publisher     TEXT,
    country       TEXT,
    quartile      TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_publications (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    paper_id          TEXT,
    journal_id        TEXT,
    publication_date  TEXT,
    paper_title       TEXT,
    citations         TEXT,
    impact_factor     TEXT,
    author_count      TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_paper_authors (
    uni_code      TEXT NOT NULL,
    source_file   TEXT NOT NULL,
    paper_id      TEXT,
    faculty_id    TEXT,
    author_order  TEXT,
    loaded_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 09: Campus & Hostels
CREATE TABLE IF NOT EXISTS staging.stg_facility_types (
    uni_code            TEXT NOT NULL,
    source_file         TEXT NOT NULL,
    facility_type_id    TEXT,
    facility_type_name  TEXT,
    facility_group      TEXT,
    unit_name           TEXT,
    loaded_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_facilities (
    uni_code          TEXT NOT NULL,
    source_file       TEXT NOT NULL,
    snapshot_id       TEXT,
    facility_type_id  TEXT,
    year              TEXT,
    units_available   TEXT,
    capacity          TEXT,
    occupied          TEXT,
    loaded_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_hostel_occupancy (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    year             TEXT,
    hostel_name      TEXT,
    rooms            TEXT,
    capacity         TEXT,
    students_living  TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Team 10: Alumni & Employment
CREATE TABLE IF NOT EXISTS staging.stg_employers (
    uni_code       TEXT NOT NULL,
    source_file    TEXT NOT NULL,
    employer_id    TEXT,
    employer_name  TEXT,
    industry       TEXT,
    city           TEXT,
    employer_size  TEXT,
    loaded_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_graduates (
    uni_code         TEXT NOT NULL,
    source_file      TEXT NOT NULL,
    student_id       TEXT,
    graduation_year  TEXT,
    final_cgpa       TEXT,
    loaded_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS staging.stg_employment_survey (
    uni_code        TEXT NOT NULL,
    source_file     TEXT NOT NULL,
    placement_id    TEXT,
    student_id      TEXT,
    employer_id     TEXT,
    job_start_date  TEXT,
    start_salary    TEXT,
    months_to_job   TEXT,
    status          TEXT,
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
