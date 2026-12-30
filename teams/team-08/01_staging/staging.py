from pathlib import Path
import pandas as pd
import sqlite3
# Source folder
staging_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH project files"
)
# SQLite database
database_path = Path(
    r"C:\Users\Dell\Downloads\university.db"
)
required_columns = [
    "journal_id",
    "journal_name",
    "publisher",
    "country",
    "quartile"
]
def run_staging():
    # Find source CSV files
    csv_files = sorted(
        file for file in staging_folder.glob("*.csv")
        if file.name.lower().startswith(
            ("general", "journal")
        )
        and file.name.lower() != "dim_journal_cleaned.csv"
    )
    if not csv_files:
        raise FileNotFoundError(
            "No source CSV files found!"
        )
    all_data = []
    for file in csv_files:
        data = pd.read_csv(
            file,
            dtype=str,
            keep_default_na=False
        )
        data.columns = (
            data.columns.str.strip().str.lower()
        )
        for column in data.columns:
            data[column] = data[column].str.strip()
        missing_columns = [
            column for column in required_columns
            if column not in data.columns
        ]
        if missing_columns:
            raise ValueError(
                f"{file.name} is missing columns: "
                f"{missing_columns}"
            )
        all_data.append(
            data[required_columns]
        )
        print(
            f"Loaded {file.name}: {len(data)} rows"
        )
    # Combine all source files
    raw_data = pd.concat(
        all_data,
        ignore_index=True
    )
    # Load raw data into SQLite staging table
    with sqlite3.connect(database_path) as conn:
        raw_data.to_sql(
            "stg_journal_raw",
            conn,
            if_exists="replace",
            index=False
        )
    print("\nSTAGING COMPLETED")
    print("Total raw rows:", len(raw_data))
if __name__ == "__main__":
    run_staging()