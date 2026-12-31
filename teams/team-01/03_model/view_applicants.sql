-- MEMBER 2: DATA VERIFICATION

-- 1. Check cleaned applicant records
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT applicant_id) AS unique_applicants
FROM clean_applicants_v4;

-- 2. Check gender distribution
SELECT gender, COUNT(*) AS total
FROM clean_applicants_v3
GROUP BY gender;

-- 3. Check city distribution
SELECT home_city, COUNT(*) AS total
FROM clean_applicants_v3
GROUP BY home_city
ORDER BY home_city;

-- 4. Check standardized DOB values
SELECT
    COUNT(*) AS total_rows,
    SUM(CASE
        WHEN standardized_dob IS NULL
          OR TRIM(standardized_dob) = ''
        THEN 1 ELSE 0
    END) AS missing_dob,
    SUM(CASE
        WHEN date(standardized_dob) IS NULL
        THEN 1 ELSE 0
    END) AS invalid_dob
FROM clean_applicants_v4;

-- 5. Check admission status records
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT applicant_id) AS unique_applicants
FROM clean_admission_status;