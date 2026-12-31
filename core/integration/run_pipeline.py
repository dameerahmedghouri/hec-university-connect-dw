"""End-to-end idempotent pipeline runner for HEC University Connect DW on Neon.

Executes:
  01_create_schemas_and_staging.sql
  02_load_staging.py
  03_clean_layer.sql
  04_shared_dimensions.sql
  05_dw_model.sql
  06_validation_tests.sql
  07_scd_behavior_tests.sql
"""

from __future__ import annotations

import os
import sys
import time
from pathlib import Path

import psycopg
from dotenv import load_dotenv

INTEGRATION_DIR = Path(__file__).resolve().parent
REPO_ROOT = INTEGRATION_DIR.parents[1]
DIMENSIONS_DIR = REPO_ROOT / "core" / "dimensions"

sys.path.insert(0, str(INTEGRATION_DIR))
from importlib import import_module  # noqa: E402


def run_sql_file(conn: psycopg.Connection, path: Path) -> None:
    sql = path.read_text(encoding="utf-8")
    t0 = time.perf_counter()
    with conn.cursor() as cur:
        cur.execute(sql)
    conn.commit()
    print(f"[OK] {path.relative_to(REPO_ROOT)} ({time.perf_counter() - t0:.2f}s)")


def report_scd_metrics(conn: psycopg.Connection) -> None:
    dimensions = [
        ("dim_university", "uni_code", "university_key", []),
        ("dim_program", "program_code", "program_key",
         ["effective_from", "effective_to", "is_current", "record_hash", "previous_department"]),
        ("dim_faculty", "faculty_id", "faculty_key",
         ["effective_from", "effective_to", "is_current", "record_hash", "previous_designation"]),
        ("dim_student", "student_id", "student_key",
         ["effective_from", "effective_to", "is_current", "record_hash"]),
        ("dim_course", "course_code", "course_key", []),
        ("dim_grade", "grade_code", "grade_key", []),
        ("dim_fee_type", "fee_type_id", "fee_type_key", []),
        ("dim_scholarship", "scholarship_id", "scholarship_key",
         ["effective_from", "effective_to", "is_current", "record_hash"]),
        ("dim_journal", "journal_id", "journal_key",
         ["effective_from", "effective_to", "is_current", "record_hash"]),
        ("dim_facility_type", "facility_type_id", "facility_type_key", []),
        ("dim_employer", "employer_id", "employer_key",
         ["effective_from", "effective_to", "is_current", "record_hash"]),
    ]
    after_selects = []
    for table, natural_key, surrogate_key, excluded in dimensions:
        attributes = "to_jsonb(d)"
        if excluded:
            excluded_sql = ", ".join(f"'{column}'" for column in excluded)
            attributes += f" - ARRAY[{excluded_sql}]"
        current = "d.is_current" if "is_current" in excluded else "TRUE"
        after_selects.append(
            f"SELECT '{table}' AS dimension_name, d.{natural_key}::text AS natural_key, "
            f"d.{surrogate_key}::text AS surrogate_key, {current} AS is_current, "
            f"{attributes} AS attributes FROM dw.{table} d"
        )

    query = f"""
        WITH after_load AS (
            {' UNION ALL '.join(after_selects)}
        ), dimensions AS (
            SELECT dimension_name FROM after_load
            UNION
            SELECT dimension_name FROM scd_run_before
        )
        SELECT dimensions.dimension_name,
            (SELECT count(*) FROM after_load a
             WHERE a.dimension_name = dimensions.dimension_name AND a.is_current
               AND NOT EXISTS (
                   SELECT 1 FROM scd_run_before b
                   WHERE b.dimension_name = a.dimension_name
                     AND b.surrogate_key = a.surrogate_key
               )) AS inserted,
            (SELECT count(*) FROM scd_run_before b
             JOIN after_load a USING (dimension_name, surrogate_key)
             WHERE b.dimension_name = dimensions.dimension_name AND b.was_current
               AND NOT a.is_current) AS expired,
            (SELECT count(*) FROM scd_run_before b
             JOIN after_load a USING (dimension_name, surrogate_key)
             WHERE b.dimension_name = dimensions.dimension_name AND b.was_current
               AND a.is_current AND b.attributes IS DISTINCT FROM a.attributes) AS updated,
            (SELECT count(*) FROM scd_run_before b
             JOIN after_load a USING (dimension_name, surrogate_key)
             WHERE b.dimension_name = dimensions.dimension_name AND b.was_current
               AND a.is_current AND b.attributes IS NOT DISTINCT FROM a.attributes) AS unchanged
        FROM dimensions
        ORDER BY dimensions.dimension_name
    """
    with conn.cursor() as cur:
        cur.execute(query)
        results = cur.fetchall()

    print("\n=== DIMENSION MERGE COUNTS ===")
    print(f"  {'dimension':<22s} {'inserted':>9s} {'updated':>9s} {'expired':>9s} {'unchanged':>10s}")
    for dimension, inserted, expired, updated, unchanged in results:
        print(f"  {dimension:<22s} {inserted:>9,d} {updated:>9,d} {expired:>9,d} {unchanged:>10,d}")


def main() -> None:
    load_dotenv(REPO_ROOT / ".env")
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise SystemExit("DATABASE_URL is not set. Add it to .env or environment.")

    start = time.perf_counter()
    with psycopg.connect(database_url) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT pg_advisory_lock(8428, 1)")
            cur.execute("""
                CREATE TEMP TABLE IF NOT EXISTS scd_run_before (
                    dimension_name TEXT NOT NULL,
                    natural_key TEXT NOT NULL,
                    surrogate_key TEXT NOT NULL,
                    was_current BOOLEAN NOT NULL,
                    attributes JSONB NOT NULL,
                    PRIMARY KEY (dimension_name, surrogate_key)
                ) ON COMMIT PRESERVE ROWS;
                TRUNCATE scd_run_before;
            """)
        conn.commit()
        run_sql_file(conn, INTEGRATION_DIR / "01_create_schemas_and_staging.sql")

        t0 = time.perf_counter()
        loader = import_module("02_load_staging")
        print("Discovering and loading university CSV batches into staging...")
        counts = loader.load_all_staging(conn)
        print(
            f"[OK] staging loaded: {len(counts)} tables, "
            f"{sum(counts.values()):,} rows ({time.perf_counter() - t0:.2f}s)"
        )

        run_sql_file(conn, INTEGRATION_DIR / "03_clean_layer.sql")
        run_sql_file(conn, DIMENSIONS_DIR / "04_shared_dimensions.sql")
        run_sql_file(conn, INTEGRATION_DIR / "05_dw_model.sql")
        report_scd_metrics(conn)

        print("\n=== VALIDATION TEST SUITE ===")
        test_sql = (INTEGRATION_DIR / "06_validation_tests.sql").read_text(encoding="utf-8")
        with conn.cursor() as cur:
            cur.execute(test_sql)
            results = cur.fetchall()

        failed = 0
        for test_id, test_name, status, bad_rows in results:
            marker = "PASS" if status == "PASS" else "FAIL"
            if status != "PASS":
                failed += 1
            print(f"  [{marker}] {test_id}  {test_name:<52s} bad_rows={bad_rows}")

        print(f"\n=== AUDIT SUMMARY (clean.etl_audit_log) ===")
        with conn.cursor() as cur:
            cur.execute("""
                SELECT table_name, staging_rows, clean_rows, rejected_rows, flagged_rows
                FROM clean.etl_audit_log
                ORDER BY audit_id;
            """)
            print(f"  {'table_name':<24s} {'staging':>8s} {'clean':>8s} {'rejected':>9s} {'flagged':>8s}")
            for row in cur.fetchall():
                print(f"  {row[0]:<24s} {row[1]:>8,d} {row[2]:>8,d} {row[3]:>9,d} {row[4]:>8,d}")

        conn.commit()
        print("\nPower BI reporting uses the dw base tables; no summary views are queried.")
        test_sql = (INTEGRATION_DIR / "07_scd_behavior_tests.sql").read_text(encoding="utf-8")
        with conn.cursor() as cur:
            cur.execute(test_sql)
            smoke_result = cur.fetchone()
        conn.commit()
        print(f"\n[OK] {smoke_result[0]}")

    elapsed = time.perf_counter() - start
    print(f"\nPipeline finished in {elapsed:.2f}s — {len(results) - failed}/{len(results)} tests PASSED.")
    if failed:
        raise SystemExit(1)



if __name__ == "__main__":
    main()
