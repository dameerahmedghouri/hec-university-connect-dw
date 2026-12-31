"""Exercise the local pipeline with isolated changes to in-memory source rows."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from run import local, read_sources


class CampusTests(unittest.TestCase):
    def test_bad_data(self):
        for table, column, value, error in [
            ("facilities", 2, "FT99", "missing local type"),
            ("facilities", 5, "12x", "Invalid facility"),
            ("hostel_occupancy", 5, "9999", "Invalid hostel"),
            ("facility_types", 2, "Different", "Conflicting type"),
            ("hostel_occupancy", 2, " ", "Invalid hostel"),
            ("facilities", 3, "2023", "Conflicting facility"),
        ]:
            with self.subTest(value=value):
                data = read_sources()
                row = list(data[table][0])
                row[column] = value
                data[table][0] = row
                with self.assertRaisesRegex(ValueError, error):
                    local(data)

    def test_views(self):
        db = local(read_sources())
        snapshot_id, capacity, occupied = db.execute(
            "SELECT snapshot_id, capacity, occupied FROM t09_dev_fact_facility_snapshot LIMIT 1"
        ).fetchone()
        ratio = db.execute(
            "SELECT utilization_ratio FROM t09_dev_v_facility_ratios WHERE snapshot_id=?",
            (snapshot_id,),
        ).fetchone()[0]
        self.assertAlmostEqual(ratio, occupied / capacity)
        db.execute("UPDATE t09_dev_fact_facility_snapshot SET capacity=0, occupied=0 "
                   "WHERE snapshot_id=?", (snapshot_id,))
        self.assertIsNone(db.execute("SELECT utilization_ratio FROM t09_dev_v_facility_ratios "
                                     "WHERE snapshot_id=?", (snapshot_id,)).fetchone()[0])
        self.assertEqual(
            db.execute(
                "SELECT COUNT(*) FROM t09_dev_v_hostel_ratios "
                "WHERE occupancy_ratio < 0 OR occupancy_ratio > 1"
            ).fetchone()[0],
            0,
        )


if __name__ == "__main__":
    unittest.main()
