-- Team 06: Tuition Fees — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T06_dim_fee_type_count' AS test, ABS(count(*) - 6) AS bad_rows FROM dw.dim_fee_type
UNION ALL
SELECT 'T06_fact_fee_count', ABS(count(*) - 6000) FROM dw.fact_fee_payment
UNION ALL
SELECT 'T06_due_total_match', CASE WHEN (SELECT sum(amount_due_pkr) FROM clean.fee_challans) = (SELECT sum(amount_due_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
UNION ALL
SELECT 'T06_paid_total_match', CASE WHEN (SELECT sum(amount_paid_pkr) FROM clean.bank_payments) = (SELECT sum(amount_paid_pkr) FROM dw.fact_fee_payment) THEN 0 ELSE 1 END
UNION ALL
SELECT 'T06_orphan_fee_keys', count(*) FROM dw.fact_fee_payment f LEFT JOIN dw.dim_student s ON s.student_key = f.student_key LEFT JOIN dw.dim_fee_type ft ON ft.fee_type_key = f.fee_type_key WHERE s.student_key IS NULL OR ft.fee_type_key IS NULL;

