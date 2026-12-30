from pathlib import Path
import pandas as pd
import sqlite3
database_path = Path(
    r"C:\Users\Dell\Downloads\university.db"
)
output_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH project files"
)
output_csv = (
    output_folder / "dim_journal_cleaned.csv"
)
def run_export_validation():
    with sqlite3.connect(database_path) as conn:
        # Read final dimension table
        data = pd.read_sql_query(
            "SELECT * FROM dim_journal",
            conn
        )
        # Verify total rows
        row_count = conn.execute(
            "SELECT COUNT(*) FROM dim_journal"
        ).fetchone()[0]
        # Verify column names
        columns = [
            row[1]
            for row in conn.execute(
                "PRAGMA table_info(dim_journal)"
            ).fetchall()
        ]
    # Export final CSV
    data.to_csv(
        output_csv,
        index=False,
        encoding="utf-8-sig"
    )
    print("FINAL VALIDATION COMPLETED")
    print("Total rows:", row_count)
    print("Columns:", columns)
    print("CSV saved to:", output_csv)
    print("\nSample records:")
    print(data.head())
if __name__ == "__main__":
    run_export_validation()