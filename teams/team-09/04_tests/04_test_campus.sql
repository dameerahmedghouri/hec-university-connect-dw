ASSERT (SELECT COUNT(*) > 0 FROM t09_stg.facility_types)
   AND (SELECT COUNT(*) > 0 FROM t09_stg.facilities)
   AND (SELECT COUNT(*) > 0 FROM t09_stg.hostel_occupancy)
AS 'Required source datasets are present';

ASSERT (SELECT COUNT(*) = COUNT(DISTINCT facility_type_id) AND COUNT(*) > 0
        FROM t09_dev.dim_facility_type)
AS 'Dimension primary key';

ASSERT (SELECT COUNT(*) = COUNT(DISTINCT snapshot_id)
        FROM t09_dev.fact_facility_snapshot)
AS 'Fact primary key';

ASSERT NOT EXISTS (SELECT f.snapshot_id FROM t09_dev.fact_facility_snapshot f
  LEFT JOIN t09_dev.dim_facility_type d ON f.facility_type_id = d.facility_type_id
  WHERE d.facility_type_id IS NULL OR f.date_key != f.year * 10000 + 101
     OR f.occupied NOT BETWEEN 0 AND f.capacity OR f.units_available < 0)
AS 'Facility foreign keys and ranges';

ASSERT (SELECT COUNT(*) = (
            SELECT COUNT(*) FROM (
                SELECT uni_code, year FROM t09_dev.fact_hostel_occupancy
                GROUP BY uni_code, year
            )
        ) FROM t09_dev.v_hostel_ratios)
   AND NOT EXISTS (SELECT uni_code, year, hostel_name FROM t09_dev.fact_hostel_occupancy
       GROUP BY uni_code, year, hostel_name HAVING COUNT(*) > 1)
   AND NOT EXISTS (SELECT uni_code, year FROM t09_dev.fact_facility_snapshot
       GROUP BY uni_code, year, facility_type_id HAVING COUNT(*) > 1)
AS 'Annual coverage';

ASSERT (SELECT COUNT(*) = (
            SELECT COUNT(*) FROM t09_dev.clean_facilities
        )
        FROM t09_dev.v_facility_ratios)
   AND NOT EXISTS (SELECT c.snapshot_id FROM t09_dev.clean_facilities c
       LEFT JOIN t09_dev.v_facility_ratios v ON c.snapshot_id = v.snapshot_id
       WHERE v.snapshot_id IS NULL OR c.uni_code != v.uni_code OR c.year != v.year
          OR c.facility_type_id != v.facility_type_id OR c.units_available != v.units_available
          OR c.capacity != v.capacity OR c.occupied != v.occupied)
AS 'Facility reconciliation';

ASSERT (SELECT COUNT(*) = (
            SELECT COUNT(*) FROM t09_dev.clean_hostels
        ) FROM t09_dev.fact_hostel_occupancy)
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
