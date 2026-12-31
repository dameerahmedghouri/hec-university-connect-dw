CREATE SCHEMA IF NOT EXISTS dw;

CREATE TABLE IF NOT EXISTS dw.dim_student
(
    student_id       VARCHAR(50) PRIMARY KEY,
    student_name     VARCHAR(150),
    gender           VARCHAR(20),
    birth_year       BIGINT,
    home_city        VARCHAR(100),
    home_province    VARCHAR(100),
    home_area_type   VARCHAR(20),
    uni_code         VARCHAR(20) NOT NULL,
    admission_year   BIGINT
);

CREATE TABLE IF NOT EXISTS dw.fact_admission
(
    admission_id       VARCHAR(50) PRIMARY KEY,
    student_id         VARCHAR(50) NOT NULL,
    uni_code           VARCHAR(20) NOT NULL,
    program_code       VARCHAR(30) NOT NULL,
    date_key           BIGINT NOT NULL,
    entry_test_marks   NUMERIC(10,2),
    merit_no           BIGINT

);

--- Load data into dim_student

INSERT INTO dw.dim_student
(
    student_id,
    student_name,
    gender,
    birth_year,
    home_city,
    home_province,
    home_area_type,
    uni_code,
    admission_year
)
SELECT DISTINCT
    a.university || '-' ||
    RIGHT(EXTRACT(YEAR FROM a.admission_date)::TEXT, 2)
    || '-' ||
    RIGHT(a.applicant_id, 5) AS student_id,

    a.name,
    a.gender,

    EXTRACT(YEAR FROM a.dob)::BIGINT,

    a.home_city,
    a.home_province,
    a.home_area_type,
    a.university,

    EXTRACT(YEAR FROM a.admission_date)::BIGINT

FROM staging.applicants_clean a

INNER JOIN staging.admission_status_clean s
    ON a.applicant_id = s.applicant_id
   AND a.university = s.university

WHERE s.status = 'Admitted'

ON CONFLICT (student_id) DO NOTHING;


-- a.home_province,
    a.home_area_type,
    a.university,

    EXTRACT(YEAR FROM a.admission_date)::BIGINT

FROM staging.applicants_clean a

INNER JOIN staging.admission_status_clean s
    ON a.applicant_id = s.applicant_id
   AND a.university = s.university

WHERE s.status = 'Admitted'

ON CONFLICT (student_id) DO NOTHING;


-- 6. Load data into fact_admission

INSERT INTO dw.fact_admission
(
    admission_id,
    student_id,
    uni_code,
    program_code,
    date_key,
    entry_test_marks,
    merit_no
)

SELECT
    'ADM-' || LPAD(
        ROW_NUMBER() OVER (
            ORDER BY a.university, a.applicant_id
        )::TEXT,
        6,
        '0'
    ) AS admission_id,

    d.student_id,

    a.university,

    a.program_code,

    TO_CHAR(a.admission_date, 'YYYYMMDD')::BIGINT
        AS date_key,

    a.entry_test_marks,

    s.merit_no

FROM staging.applicants_clean a

INNER JOIN staging.admission_status_clean s
    ON a.applicant_id = s.applicant_id
   AND a.university = s.university

INNER JOIN dw.dim_student d
    ON d.student_id =
       a.university || '-' ||
       RIGHT(EXTRACT(YEAR FROM a.admission_date)::TEXT, 2)
       || '-' ||
       RIGHT(a.applicant_id, 5)

WHERE s.status = 'Admitted'
  AND a.entry_test_marks BETWEEN 0 AND 100

ON CONFLICT (admission_id) DO NOTHING;


------------------------------------------------


ALTER TABLE dw.fact_admission
ADD CONSTRAINT fk_admission_student
FOREIGN KEY (student_id)
REFERENCES dw.dim_student(student_id);

