-- TEST LAYER: ETL ke baad row counts, keys, relationships aur data quality validate karein.
-- =====================================================================
-- 03_data_quality_checks.sql
-- ETL ke baad validation. Har query ka "expected" comment mein likha hai.
-- =====================================================================

-- 1. Row count reconciliation: staging = fact + rejected   (expected: difference = 0)
SELECT (SELECT count(*) FROM stg.scholarship_awards_raw)                        AS staging_rows,
       (SELECT count(*) FROM dw.fact_scholarship_award)                         AS fact_rows,
       (SELECT count(*) FROM clean.etl_rejected_records
         WHERE source_table = 'scholarship_awards_raw')                         AS rejected_rows,
       (SELECT count(*) FROM stg.scholarship_awards_raw)
     - (SELECT count(*) FROM dw.fact_scholarship_award)
     - (SELECT count(*) FROM clean.etl_rejected_records
         WHERE source_table = 'scholarship_awards_raw')                         AS difference;

-- 2. Har source file se kitni rows aayin aur kitni fact mein pohanchi
SELECT s.source_file,
       count(*)                                  AS staging_rows,
       count(f.award_key)                        AS loaded_in_fact
FROM stg.scholarship_awards_raw s
LEFT JOIN dw.fact_scholarship_award f ON f.award_id = upper(btrim(s.award_id))
GROUP BY s.source_file
ORDER BY s.source_file;

-- 3. Orphan foreign keys (expected: sab 0)
SELECT 'student'     AS fk, count(*) AS orphans FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_student            d ON d.student_key     = f.student_key     WHERE d.student_key     IS NULL
UNION ALL
SELECT 'university',        count(*) FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_university         d ON d.university_key  = f.university_key  WHERE d.university_key  IS NULL
UNION ALL
SELECT 'scholarship',       count(*) FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_scholarship_program d ON d.scholarship_key = f.scholarship_key WHERE d.scholarship_key IS NULL
UNION ALL
SELECT 'date',              count(*) FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_date               d ON d.date_key        = f.award_date_key  WHERE d.date_key        IS NULL
UNION ALL
SELECT 'status',            count(*) FROM dw.fact_scholarship_award f LEFT JOIN dw.dim_award_status       d ON d.status_key      = f.status_key      WHERE d.status_key      IS NULL;

-- 4. Duplicate business keys (expected: 0 rows)
SELECT award_id, count(*) FROM dw.fact_scholarship_award GROUP BY award_id HAVING count(*) > 1;
SELECT scholarship_id, count(*) FROM dw.dim_scholarship_program GROUP BY scholarship_id HAVING count(*) > 1;
SELECT student_id, count(*) FROM dw.dim_student GROUP BY student_id HAVING count(*) > 1;

-- 5. Staging mein same scholarship_id ke different attributes (expected: 0 rows)
--    Agar yahan rows aayen to files mein programs ki definitions conflict kar rahi hain.
SELECT upper(btrim(scholarship_id)) AS scholarship_id,
       count(DISTINCT (btrim(scholarship_name), btrim(scholarship_type), btrim(funder), btrim(max_amount_pkr))) AS versions
FROM stg.scholarship_programs_raw
GROUP BY 1
HAVING count(DISTINCT (btrim(scholarship_name), btrim(scholarship_type), btrim(funder), btrim(max_amount_pkr))) > 1;

-- 6. NULL / invalid values fact mein (expected: sab 0)
SELECT count(*) FILTER (WHERE amount_awarded_pkr IS NULL) AS null_amount,
       count(*) FILTER (WHERE amount_awarded_pkr < 0)     AS negative_amount,
       count(*) FILTER (WHERE award_date_key IS NULL)     AS null_date
FROM dw.fact_scholarship_award;

-- 7. Rejected records ka summary (expected: koi row nahi, agar data saaf hai)
SELECT source_table, reject_reason, count(*) AS rows_rejected
FROM clean.etl_rejected_records
GROUP BY source_table, reject_reason
ORDER BY rows_rejected DESC;

-- 8. Business rule warning: award amount program ki max limit se zyada
--    (data delete nahi kiya, sirf flag kiya gaya hai: exceeds_program_max)
SELECT p.scholarship_id, p.scholarship_name, p.max_amount_pkr,
       count(*) FILTER (WHERE f.exceeds_program_max) AS awards_over_limit,
       count(*)                                       AS total_awards
FROM dw.fact_scholarship_award f
JOIN dw.dim_scholarship_program p USING (scholarship_key)
GROUP BY p.scholarship_id, p.scholarship_name, p.max_amount_pkr
ORDER BY p.scholarship_id;

-- 9. Student admission year aur award date ka logic (award, admission se pehle nahi hona chahiye)
--    Ye sirf warning check hai.
SELECT count(*) AS awards_before_admission_year
FROM dw.fact_scholarship_award f
JOIN dw.dim_student st ON st.student_key = f.student_key
JOIN dw.dim_date    d  ON d.date_key     = f.award_date_key
WHERE d.calendar_year < st.admission_year;
