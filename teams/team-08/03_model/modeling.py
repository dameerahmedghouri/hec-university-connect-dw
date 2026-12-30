from pathlib import Path
import sqlite3
database_path = Path(
    r"C:\Users\Dell\Downloads\university.db"
)
def run_dimension():
    with sqlite3.connect(database_path) as conn:
        # Read cleaned data
        cleaned_data = conn.execute("""
            SELECT
                journal_id,
                journal_name,
                publisher,
                country,
                quartile
            FROM stg_journal_cleaned
        """).fetchall()
        # Create dimension table
        conn.execute(
            "DROP TABLE IF EXISTS dim_journal"
        )
        conn.execute("""
            CREATE TABLE dim_journal (

                journal_id TEXT PRIMARY KEY,

                journal_name TEXT NOT NULL,

                publisher TEXT NOT NULL,

                country TEXT NOT NULL,

                quartile TEXT NOT NULL
                    CHECK (
                        quartile IN (
                            'Q1',
                            'Q2',
                            'Q3',
                            'Q4',
                            'UNKNOWN'
                        )
                    )
            )
        """)
        # Insert cleaned records
        conn.executemany("""
            INSERT INTO dim_journal (
                journal_id,
                journal_name,
                publisher,
                country,
                quartile
            )
            VALUES (?, ?, ?, ?, ?)
        """, cleaned_data)
        conn.commit()
    print("DIMENSION TABLE CREATED SUCCESSFULLY")
    print("Table name: dim_journal")
if __name__ == "__main__":
    run_dimension()