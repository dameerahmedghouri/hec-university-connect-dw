-- Compare the same type across universities. Format ratios as percentages.
SELECT year, uni_code, facility_type_name, units_available, unit_name,
       capacity, occupied, unused_capacity, utilization_ratio
FROM t09_dev.v_facility_ratios
ORDER BY year DESC, facility_type_name, utilization_ratio DESC;

SELECT year, uni_code, rooms, beds, residents, vacant_beds, occupancy_ratio
FROM t09_dev.v_hostel_ratios
ORDER BY year DESC, occupancy_ratio DESC;
