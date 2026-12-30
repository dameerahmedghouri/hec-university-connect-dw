from pathlib import Path
import pandas as pd
import sqlite3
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
def run_cleaning():
    with sqlite3.connect(database_path) as conn:
        data = pd.read_sql_query(
            "SELECT * FROM stg_journal_raw",
            conn
        )
    # Clean whitespace
    for column in required_columns:
        data[column] = (
            data[column]
            .fillna("")
            .astype(str)
            .str.strip()
        )
    print("Raw rows:", len(data))
    # Replace empty values
    data = data.replace("", pd.NA)
    # Remove rows missing required fields
    missing_required = (
        data["journal_id"].isna()
        | data["journal_name"].isna()
    )
    print(
        "Rows removed for missing ID/name:",
        int(missing_required.sum())
    )
    data = data.loc[
        ~missing_required
    ].copy()
    # Handle missing values
    data["publisher"] = (
        data["publisher"].fillna("UNKNOWN")
    )
    data["country"] = (
        data["country"].fillna("UNKNOWN")
    )
    data["quartile"] = (
        data["quartile"]
        .fillna("UNKNOWN")
        .str.upper()
    )
    # Validate quartile values
    valid_quartiles = {
        "Q1", "Q2", "Q3", "Q4", "UNKNOWN"
    }
    data.loc[
        ~data["quartile"].isin(valid_quartiles),
        "quartile"
    ] = "UNKNOWN"
    # Remove exact duplicate rows
    before = len(data)
    data = data.drop_duplicates()
    print(
        "Exact duplicate rows removed:",
        before - len(data)
    )
    # Keep one record per journal ID
    before = len(data)
    data = data.drop_duplicates(
        subset=["journal_id"],
        keep="first"
    )
    print(
        "Duplicate journal IDs removed:",
        before - len(data)
    )
    # Reserve UNKNOWN for the standard record
    data = data[
        data["journal_id"].str.upper() != "UNKNOWN"
    ].copy()
    # Add one UNKNOWN record
    unknown_row = pd.DataFrame([{
        "journal_id": "UNKNOWN",
        "journal_name": "UNKNOWN",
        "publisher": "UNKNOWN",
        "country": "UNKNOWN",
        "quartile": "UNKNOWN"
    }])
    cleaned_data = pd.concat(
        [data[required_columns], unknown_row],
        ignore_index=True
    )
    cleaned_data = (
        cleaned_data
        .sort_values("journal_id")
        .reset_index(drop=True)
    )
    # Save cleaned data to SQLite
    with sqlite3.connect(database_path) as conn:

        cleaned_data.to_sql(
            "stg_journal_cleaned",
            conn,
            if_exists="replace",
            index=False
        )
    print("\nDATA CLEANING COMPLETED")
    print(
        "Cleaned rows including UNKNOWN:",
        len(cleaned_data)
    )
if __name__ == "__main__":
    run_cleaning()