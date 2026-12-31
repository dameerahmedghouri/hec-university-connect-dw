-- 04_TESTING.SQL
-- Run after cleaning and modeling. Each query should return zero problem rows
-- unless noted otherwise.

-- 1. NULL checks in cleaned data
SELECT * FROM fee_dw.clean_fee_challans
WHERE challan_no IS NULL OR student_id IS NULL OR fee_type_id IS NULL
   OR amount_due IS NULL OR due_date IS NULL OR semester IS NULL;

-- 2. Duplicate business keys
SELECT challan_no, COUNT(*)
FROM fee_dw.clean_fee_challans
GROUP BY challan_no HAVING COUNT(*) > 1;

SELECT fee_type_id, COUNT(*)
FROM fee_dw.clean_fee_types
GROUP BY fee_type_id HAVING COUNT(*) > 1;

-- 3. Invalid amounts
SELECT * FROM fee_dw.clean_fee_challans
WHERE amount_due <= 0;

-- 4. Orphan fee types (should return zero)
SELECT c.*
FROM fee_dw.clean_fee_challans c
LEFT JOIN fee_dw.clean_fee_types t USING (fee_type_id)
WHERE t.fee_type_id IS NULL;

-- 5. Referential integrity in fact table (should return zero)
SELECT f.*
FROM fee_dw.fact_fee_challan f
LEFT JOIN fee_dw.dim_student s USING (student_key)
LEFT JOIN fee_dw.dim_fee_type ft USING (fee_type_key)
LEFT JOIN fee_dw.dim_semester sem USING (semester_key)
WHERE s.student_key IS NULL OR ft.fee_type_key IS NULL
   OR sem.semester_key IS NULL;

-- 6. Row-count reconciliation
SELECT
 (SELECT COUNT(*) FROM fee_dw.stg_fee_challans) AS staging_rows,
 (SELECT COUNT(*) FROM fee_dw.clean_fee_challans) AS clean_rows,
 (SELECT COUNT(*) FROM fee_dw.reject_fee_challans) AS rejected_rows,
 (SELECT COUNT(*) FROM fee_dw.fact_fee_challan) AS fact_rows;

-- 7. Duplicate check across staging (inspect exact duplicates)
SELECT challan_no, student_id, fee_type_id, amount_due, due_date, semester,
       COUNT(*) AS occurrences
FROM fee_dw.stg_fee_challans
GROUP BY challan_no, student_id, fee_type_id, amount_due, due_date, semester
HAVING COUNT(*) > 1;

-- 8. Value distribution / suspicious outliers (review, do not auto-delete)
SELECT MIN(amount_due) AS min_amount, MAX(amount_due) AS max_amount,
       AVG(amount_due) AS avg_amount, PERCENTILE_CONT(0.95)
       WITHIN GROUP (ORDER BY amount_due) AS p95_amount
FROM fee_dw.clean_fee_challans;

-- 9. Date range review
SELECT MIN(due_date) AS earliest_due_date, MAX(due_date) AS latest_due_date,
       COUNT(*) AS total_records
FROM fee_dw.clean_fee_challans;

-- 10. Refundable flag domain check
SELECT * FROM fee_dw.clean_fee_types
WHERE is_refundable_flag NOT IN (0,1);

-- 11. Reject reasons summary
SELECT reject_reason, COUNT(*) AS rejected_records
FROM fee_dw.reject_fee_challans
GROUP BY reject_reason
ORDER BY COUNT(*) DESC;

SELECT reject_reason, COUNT(*) AS rejected_records
FROM fee_dw.reject_fee_types
GROUP BY reject_reason
ORDER BY COUNT(*) DESC;
