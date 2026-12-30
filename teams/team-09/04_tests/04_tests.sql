-- Team 09: Campus & Hostels — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T09_dim_facility_type_key_unique' AS test,
       count(*) - count(DISTINCT facility_type_id) AS bad_rows FROM dw.dim_facility_type
UNION ALL
SELECT 'T09_fact_facility_source_match',
       ABS((SELECT count(*) FROM dw.fact_facility_snapshot)
           - (SELECT count(*) FROM clean.facilities))
UNION ALL
SELECT 'T09_ratio_view_source_match',
       ABS((SELECT count(*) FROM dw.v_facility_ratios)
           - (SELECT count(*) FROM clean.facilities))
UNION ALL
SELECT 'T09_hostel_view_source_match',
       ABS((SELECT count(*) FROM dw.v_hostel_occupancy)
           - (SELECT count(*) FROM clean.hostel_occupancy))
UNION ALL
SELECT 'T09_orphan_facility_keys', count(*) FROM dw.fact_facility_snapshot f LEFT JOIN dw.dim_facility_type ft ON ft.facility_type_key = f.facility_type_key LEFT JOIN dw.dim_university u ON u.university_key = f.university_key WHERE ft.facility_type_key IS NULL OR u.university_key IS NULL;

