-- Create staging schema
CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE staging.applicants_raw
(
    applicant_id       VARCHAR(50),
    name               VARCHAR(150),
    gender             VARCHAR(20),
    dob                VARCHAR(30),
    home_city          VARCHAR(100),
    home_province      VARCHAR(100),
    home_area_type     VARCHAR(30),
    program_code       VARCHAR(30),
    entry_test_marks   NUMERIC(10,2),
    admission_date     VARCHAR(30),
    university         VARCHAR(20)
);

CREATE TABLE staging.admission_status_raw
(
    university      VARCHAR(20),
    applicant_id    VARCHAR(50),
    status          VARCHAR(30),
    merit_no        INTEGER
);

-- ==========================================
-- STEP 1: CLEAN APPLICANTS DATA
-- ==========================================

DROP TABLE IF EXISTS staging.applicants_clean;

CREATE TABLE staging.applicants_clean AS

WITH cleaned AS
(
    SELECT DISTINCT ON (UPPER(TRIM(applicant_id)))

        UPPER(TRIM(applicant_id)) AS applicant_id,

        INITCAP(LOWER(TRIM(name))) AS name,

        CASE
            WHEN UPPER(TRIM(gender)) IN ('M', 'MALE')
                THEN 'Male'
            WHEN UPPER(TRIM(gender)) IN ('F', 'FEMALE')
                THEN 'Female'
            ELSE 'Other'
        END AS gender,

        CASE
            WHEN TRIM(dob) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN TO_DATE(TRIM(dob), 'YYYY-MM-DD')

            WHEN TRIM(dob) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN TO_DATE(TRIM(dob), 'DD/MM/YYYY')

            WHEN TRIM(dob) ~ '^[0-9]{2}-[A-Za-z]{3}-[0-9]{4}$'
                THEN TO_DATE(TRIM(dob), 'DD-Mon-YYYY')

            ELSE NULL
        END AS dob,

        CASE UPPER(TRIM(home_city))
            WHEN 'KHI' THEN 'Karachi'
            WHEN 'HYD' THEN 'Hyderabad'
            WHEN 'PEW' THEN 'Peshawar'
            WHEN 'SKR' THEN 'Sukkur'
            WHEN 'FSD' THEN 'Faisalabad'
            WHEN 'ISB' THEN 'Islamabad'
            WHEN 'PINDI' THEN 'Rawalpindi'
            WHEN 'LHR' THEN 'Lahore'
            WHEN 'MUX' THEN 'Multan'
            ELSE INITCAP(LOWER(TRIM(home_city)))
        END AS home_city,

        INITCAP(LOWER(TRIM(home_province)))
            AS home_province,

        INITCAP(LOWER(TRIM(home_area_type)))
            AS home_area_type,

        UPPER(TRIM(program_code))
            AS program_code,

        entry_test_marks,

        CASE
            WHEN TRIM(admission_date) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN TO_DATE(TRIM(admission_date), 'YYYY-MM-DD')

            WHEN TRIM(admission_date) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN TO_DATE(TRIM(admission_date), 'DD/MM/YYYY')

            WHEN TRIM(admission_date) ~ '^[0-9]{2}-[A-Za-z]{3}-[0-9]{4}$'
                THEN TO_DATE(TRIM(admission_date), 'DD-Mon-YYYY')

            ELSE NULL
        END AS admission_date,

        CASE
            WHEN UPPER(TRIM(university)) = 'MUEST' THEN 'MUET'
            WHEN UPPER(TRIM(university)) = 'QUA' THEN 'QAU'
            ELSE UPPER(TRIM(university))
        END AS university

    FROM staging.applicants_raw

    ORDER BY
        UPPER(TRIM(applicant_id))
)

SELECT *
FROM cleaned;


-- ==========================================
-- STEP 2: CLEAN ADMISSION STATUS DATA
-- ==========================================

DROP TABLE IF EXISTS staging.admission_status_clean;

CREATE TABLE staging.admission_status_clean AS

WITH cleaned AS
(
    SELECT DISTINCT ON
    (
        UPPER(TRIM(applicant_id)),
        UPPER(TRIM(university))
    )

        UPPER(TRIM(applicant_id)) AS applicant_id,

        CASE
            WHEN UPPER(TRIM(university)) = 'MUEST'
                THEN 'MUET'
            WHEN UPPER(TRIM(university)) = 'QUA'
                THEN 'QAU'
            ELSE UPPER(TRIM(university))
        END AS university,

        CASE
            WHEN UPPER(TRIM(status)) = 'ADMITTED'
                THEN 'Admitted'
            WHEN UPPER(TRIM(status)) = 'REJECTED'
                THEN 'Rejected'
            WHEN UPPER(TRIM(status)) = 'WAITING'
                THEN 'Waiting'
            ELSE 'Unknown'
        END AS status,

        merit_no

    FROM staging.admission_status_raw

    ORDER BY
        UPPER(TRIM(applicant_id)),
        UPPER(TRIM(university))
)

SELECT *
FROM cleaned;


-- Applicants primary key

ALTER TABLE staging.applicants_clean
ADD PRIMARY KEY (applicant_id);


-- Admission status primary key

ALTER TABLE staging.admission_status_clean
ADD PRIMARY KEY (applicant_id);

-- Validate cleaned data

-- Total cleaned applicants

SELECT COUNT(*)
FROM staging.applicants_clean;


-- Total cleaned admission status

SELECT COUNT(*)
FROM staging.admission_status_clean;


-- University-wise applicant count

SELECT university, COUNT(*)
FROM staging.applicants_clean
GROUP BY university
ORDER BY university;


-- Gender distribution

SELECT gender, COUNT(*)
FROM staging.applicants_clean
GROUP BY gender;


-- Admission status distribution

SELECT status, COUNT(*)
FROM staging.admission_status_clean
GROUP BY status;


-- Check duplicate applicants

SELECT applicant_id, COUNT(*)
FROM staging.applicants_clean
GROUP BY applicant_id
HAVING COUNT(*) > 1;


-- Check invalid entry test marks

SELECT *
FROM staging.applicants_clean
WHERE entry_test_marks IS NULL
   OR entry_test_marks < 0
   OR entry_test_marks > 100;


-- Check missing dates

SELECT *
FROM staging.applicants_clean
WHERE dob IS NULL
   OR admission_date IS NULL;

   
-- Check applicants aur admission status matching

-- Applicants without admission status

SELECT a.applicant_id, a.university
FROM staging.applicants_clean a
LEFT JOIN staging.admission_status_clean s
    ON a.applicant_id = s.applicant_id
   AND a.university = s.university
WHERE s.applicant_id IS NULL;


-- Admission status without applicant record

SELECT s.applicant_id, s.university
FROM staging.admission_status_clean s
LEFT JOIN staging.applicants_clean a
    ON s.applicant_id = a.applicant_id
   AND s.university = a.university
WHERE a.applicant_id IS NULL;


-----------------
-- Step 6: Final cleaned data summary
----------------

SELECT
    a.university,
    COUNT(*) AS total_applicants,

    COUNT(*) FILTER (
        WHERE s.status = 'Admitted'
    ) AS admitted,

    COUNT(*) FILTER (
        WHERE s.status = 'Rejected'
    ) AS rejected,

    COUNT(*) FILTER (
        WHERE s.status = 'Waiting'
    ) AS waiting

FROM staging.applicants_clean a

LEFT JOIN staging.admission_status_clean s
    ON a.applicant_id = s.applicant_id
   AND a.university = s.university

GROUP BY a.university
ORDER BY a.university;

