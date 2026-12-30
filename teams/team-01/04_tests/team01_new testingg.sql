SELECT 'applicants_raw' AS table_name, COUNT(*) AS total_records
FROM staging.applicants_raw

UNION ALL

SELECT 'admission_status_raw', COUNT(*)
FROM staging.admission_status_raw

UNION ALL

SELECT 'applicants_clean', COUNT(*)
FROM staging.applicants_clean

UNION ALL

SELECT 'admission_status_clean', COUNT(*)
FROM staging.admission_status_clean

UNION ALL

SELECT 'dim_student', COUNT(*)
FROM dw.dim_student

UNION ALL

SELECT 'fact_admission', COUNT(*)
FROM dw.fact_admission;

---------------
SELECT student_id, COUNT(*)
FROM dw.dim_student
GROUP BY student_id
HAVING COUNT(*) > 1;

----------------

SELECT admission_id, COUNT(*)
FROM dw.fact_admission
GROUP BY admission_id
HAVING COUNT(*) > 1;

-----------------

SELECT *
FROM dw.dim_student
WHERE student_id IS NULL
   OR student_name IS NULL
   OR gender IS NULL
   OR uni_code IS NULL
   OR admission_year IS NULL;

   -----------------

   SELECT *
FROM dw.fact_admission
WHERE admission_id IS NULL
   OR student_id IS NULL
   OR uni_code IS NULL
   OR program_code IS NULL
   OR date_key IS NULL;

-- Entry test marks check karo

SELECT *
FROM dw.fact_admission
WHERE entry_test_marks < 0
   OR entry_test_marks > 100
   OR entry_test_marks IS NULL;

-- Foreign key matching check
SELECT f.*
FROM dw.fact_admission f
LEFT JOIN dw.dim_student d
    ON f.student_id = d.student_id
WHERE d.student_id IS NULL;

