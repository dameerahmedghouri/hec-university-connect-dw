-- Team 06: Tuition Fees — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T06_dim_fee_type_key_unique' AS test,
       count(*) - count(DISTINCT fee_type_id) AS bad_rows FROM dw.dim_fee_type
UNION ALL
SELECT 'T06_fact_fee_source_match',
       ABS((SELECT count(*) FROM dw.fact_fee_payment)
           - (SELECT count(*) FROM clean.fee_challans))
UNION ALL
SELECT 'T06_due_total_match', CASE WHEN (SELECT sum(amount_due_pkr) FROM clean.fee_challans) = (SELECT sum(amount_due_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
UNION ALL
SELECT 'T06_paid_total_match', CASE WHEN (SELECT sum(amount_paid_pkr) FROM clean.bank_payments) = (SELECT sum(amount_paid_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
UNION ALL
SELECT 'T06_orphan_fee_keys', count(*) FROM dw.fact_fee_payment f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_fee_type ft ON ft.fee_type_key = f.fee_type_key WHERE s.student_key IS NULL OR ft.fee_type_key IS NULL;

