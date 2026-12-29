-- Baseline for the 15 supplied files. Review before accepting a new reporting year.
ASSERT (SELECT COUNT(*) = 40 FROM t09_stg.facility_types)
   AND (SELECT COUNT(*) = 160 FROM t09_stg.facilities)
   AND (SELECT COUNT(*) = 60 FROM t09_stg.hostel_occupancy)
AS 'Unexpected source counts';

ASSERT (SELECT COUNT(*) = 8 AND COUNT(DISTINCT facility_type_id) = 8
        FROM t09_dev.dim_facility_type)
AS 'Dimension primary key';

ASSERT (SELECT COUNT(*) = 160 AND COUNT(DISTINCT snapshot_id) = 160
        FROM t09_dev.fact_facility_snapshot)
AS 'Fact primary key';

ASSERT NOT EXISTS (SELECT f.snapshot_id FROM t09_dev.fact_facility_snapshot f
  LEFT JOIN t09_dev.dim_facility_type d ON f.facility_type_id = d.facility_type_id
  WHERE d.facility_type_id IS NULL OR f.date_key != f.year * 10000 + 101
     OR f.occupied NOT BETWEEN 0 AND f.capacity OR f.units_available < 0)
AS 'Facility foreign keys and ranges';

ASSERT (SELECT COUNT(*) = 20 FROM t09_dev.v_hostel_ratios)
   AND NOT EXISTS (SELECT uni_code, year FROM t09_dev.fact_hostel_occupancy
       GROUP BY uni_code, year HAVING COUNT(DISTINCT hostel_name) != 3 OR COUNT(*) != 3)
   AND NOT EXISTS (SELECT uni_code, year FROM t09_dev.fact_facility_snapshot
       GROUP BY uni_code, year HAVING COUNT(DISTINCT facility_type_id) != 8 OR COUNT(*) != 8)
AS 'Annual coverage';

ASSERT (SELECT COUNT(*) = 160 AND SUM(capacity) = 253877 AND SUM(occupied) = 205763
        FROM t09_dev.v_facility_ratios)
   AND NOT EXISTS (SELECT c.snapshot_id FROM t09_dev.clean_facilities c
       LEFT JOIN t09_dev.v_facility_ratios v ON c.snapshot_id = v.snapshot_id
       WHERE v.snapshot_id IS NULL OR c.uni_code != v.uni_code OR c.year != v.year
          OR c.facility_type_id != v.facility_type_id OR c.units_available != v.units_available
          OR c.capacity != v.capacity OR c.occupied != v.occupied)
AS 'Facility reconciliation';

ASSERT (SELECT COUNT(*) = 60 AND SUM(rooms) = 6287 AND SUM(capacity) = 12574
          AND SUM(students_living) = 10388 FROM t09_dev.fact_hostel_occupancy)
   AND NOT EXISTS (SELECT c.uni_code FROM t09_dev.clean_hostels c
       LEFT JOIN t09_dev.fact_hostel_occupancy f
         ON c.uni_code = f.uni_code AND c.year = f.year AND c.hostel_name = f.hostel_name
       WHERE f.hostel_name IS NULL OR c.rooms != f.rooms OR c.capacity != f.capacity
          OR c.students_living != f.students_living)
AS 'Hostel reconciliation';

ASSERT NOT EXISTS (SELECT snapshot_id FROM t09_dev.v_facility_ratios
  WHERE unused_capacity != capacity - occupied
     OR (capacity = 0 AND utilization_ratio IS NOT NULL)
     OR (capacity > 0 AND (utilization_ratio IS NULL
         OR ABS(utilization_ratio * capacity - occupied) > 0.000001)))
AS 'Facility ratio';

ASSERT NOT EXISTS (SELECT uni_code FROM t09_dev.v_hostel_ratios
  WHERE vacant_beds != beds - residents
     OR (beds = 0 AND occupancy_ratio IS NOT NULL)
     OR (beds > 0 AND (occupancy_ratio IS NULL
         OR ABS(occupancy_ratio * beds - residents) > 0.000001)))
AS 'Hostel ratio';
