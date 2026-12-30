import sqlite3
import pandas as pd
from pathlib import Path

# Project folder
base_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH PUBLICATIONS"
)

# Database path
database_path = base_folder / "DWH_PUBLICATIONS.db"

connection = sqlite3.connect(database_path)

try:

    cursor = connection.cursor()

    # Check table existence
    cursor.execute("""
        SELECT name
        FROM sqlite_master
        WHERE type='table'
        AND name='fact_publication'
    """)

    table = cursor.fetchone()

    if table is None:
        raise ValueError("Fact table does not exist!")

    # Total records
    cursor.execute("""
        SELECT COUNT(*)
        FROM fact_publication
    """)

    total_records = cursor.fetchone()[0]

    # Unique paper IDs
    cursor.execute("""
        SELECT COUNT(DISTINCT paper_id)
        FROM fact_publication
    """)

    unique_ids = cursor.fetchone()[0]

    # Missing paper IDs
    cursor.execute("""
        SELECT COUNT(*)
        FROM fact_publication
        WHERE paper_id IS NULL
        OR TRIM(paper_id) = ''
    """)

    missing_paper_ids = cursor.fetchone()[0]

    # Missing journal IDs
    cursor.execute("""
        SELECT COUNT(*)
        FROM fact_publication
        WHERE journal_id IS NULL
        OR TRIM(journal_id) = ''
    """)

    missing_journal_ids = cursor.fetchone()[0]

    # Missing publication dates
    cursor.execute("""
        SELECT COUNT(*)
        FROM fact_publication
        WHERE publication_date IS NULL
        OR TRIM(publication_date) = ''
    """)

    missing_dates = cursor.fetchone()[0]

    # Display sample records
    sample_data = pd.read_sql_query("""
        SELECT *
        FROM fact_publication
        LIMIT 5
    """, connection)

    # Display results
    print("\nFINAL TESTING RESULTS")
    print("---------------------")

    print("Table Exists: YES")
    print("Total Records:", total_records)
    print("Unique Paper IDs:", unique_ids)
    print("Missing Paper IDs:", missing_paper_ids)
    print("Missing Journal IDs:", missing_journal_ids)
    print("Missing Publication Dates:", missing_dates)

    print("\nSample Records:")
    print(sample_data)

    # Final checks
    if total_records != unique_ids:
        raise ValueError("Primary key uniqueness test failed!")

    if missing_paper_ids > 0:
        raise ValueError("Missing paper IDs found!")

    print("\nALL TESTS PASSED SUCCESSFULLY!")

    # Save testing report
    report_path = base_folder / "fact_publication_testing_report.txt"

    with open(report_path, "w", encoding="utf-8") as report:

        report.write("FACT PUBLICATION TESTING REPORT\n")
        report.write("--------------------------------\n")

        report.write(f"Total Records: {total_records}\n")
        report.write(f"Unique Paper IDs: {unique_ids}\n")
        report.write(f"Missing Paper IDs: {missing_paper_ids}\n")
        report.write(f"Missing Journal IDs: {missing_journal_ids}\n")
        report.write(f"Missing Publication Dates: {missing_dates}\n")

        report.write("\nALL TESTS PASSED SUCCESSFULLY!")

    print("\nTesting Report Saved:", report_path)

finally:

    connection.close()