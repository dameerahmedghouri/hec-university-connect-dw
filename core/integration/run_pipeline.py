"""End-to-end idempotent pipeline runner for HEC University Connect DW on Neon.

Executes:
  01_create_schemas_and_staging.sql
  02_load_staging.py
  03_clean_layer.sql
  04_shared_dimensions.sql
  05_dw_model.sql
  06_validation_tests.sql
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


def main() -> None:
    load_dotenv(REPO_ROOT / ".env")
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise SystemExit("DATABASE_URL is not set. Add it to .env or environment.")

    start = time.perf_counter()
    with psycopg.connect(database_url) as conn:
        run_sql_file(conn, INTEGRATION_DIR / "01_create_schemas_and_staging.sql")
        run_sql_file(conn, INTEGRATION_DIR / "00_remove_dw_reporting_views.sql")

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

        print("\nPower BI reporting uses the dw base tables; no summary views are queried.")

    elapsed = time.perf_counter() - start
    print(f"\nPipeline finished in {elapsed:.2f}s — {len(results) - failed}/{len(results)} tests PASSED.")
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
