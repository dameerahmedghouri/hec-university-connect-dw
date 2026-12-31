import pandas as pd
import sqlite3
from pathlib import Path

# Project folder
base_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH PUBLICATIONS"
)

# Input cleaned CSV
cleaned_path = base_folder / "fact_publication_cleaned.csv"

# Database path
database_path = base_folder / "DWH_PUBLICATIONS.db"

# Read cleaned data
df = pd.read_csv(cleaned_path)

# Check Primary Key
if df["paper_id"].isna().any():
    raise ValueError("paper_id contains missing values!")

if df["paper_id"].astype(str).str.strip().eq("").any():
    raise ValueError("paper_id contains blank values!")

if df["paper_id"].duplicated().any():
    raise ValueError("Duplicate paper_id values found!")

# Connect to SQLite
connection = sqlite3.connect(database_path)

try:

    cursor = connection.cursor()

    # Create fact table
    cursor.execute("""
        DROP TABLE IF EXISTS fact_publication
    """)

    cursor.execute("""
        CREATE TABLE fact_publication (

            paper_id TEXT PRIMARY KEY NOT NULL,
            journal_id TEXT,
            publication_date TEXT,
            paper_title TEXT,
            citations INTEGER,
            impact_factor REAL,
            author_count INTEGER

        )
    """)

    # Insert cleaned records
    records = []

    for _, row in df.iterrows():

        record = tuple(
            None if pd.isna(value) else value
            for value in row
        )

        records.append(record)

    cursor.executemany("""
        INSERT INTO fact_publication (
            paper_id,
            journal_id,
            publication_date,
            paper_title,
            citations,
            impact_factor,
            author_count
        )
        VALUES (?, ?, ?, ?, ?, ?, ?)
    """, records)

    connection.commit()

    print("FACT TABLE CREATED SUCCESSFULLY!")
    print("Table Name: fact_publication")
    print("Database:", database_path)
    print("Inserted Records:", len(records))

except Exception:

    connection.rollback()
    raise

finally:

    connection.close()