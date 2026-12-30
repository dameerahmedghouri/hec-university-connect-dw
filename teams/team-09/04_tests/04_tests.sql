-- Team 09: Campus & Hostels — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T09_dim_facility_type_count' AS test, ABS(count(*) - 8) AS bad_rows FROM dw.dim_facility_type
UNION ALL
SELECT 'T09_fact_facility_count', ABS(count(*) - 160) FROM dw.fact_facility_snapshot
UNION ALL
SELECT 'T09_ratio_view_count', ABS(count(*) - 160) FROM dw.v_facility_ratios
UNION ALL
SELECT 'T09_hostel_view_count', ABS(count(*) - 60) FROM dw.v_hostel_occupancy
UNION ALL
SELECT 'T09_orphan_facility_keys', count(*) FROM dw.fact_facility_snapshot f LEFT JOIN dw.dim_facility_type ft ON ft.facility_type_key = f.facility_type_key LEFT JOIN dw.dim_university u ON u.university_key = f.university_key WHERE ft.facility_type_key IS NULL OR u.university_key IS NULL;

