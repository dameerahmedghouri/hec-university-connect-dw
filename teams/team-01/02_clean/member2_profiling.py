import sqlite3
import pandas as pd

conn = sqlite3.connect("hec_data_warehouse.db")

tables = ["stg_applicants", "stg_admission_status"]

for table in tables:
    df = pd.read_sql_query(f'SELECT * FROM "{table}"', conn)

    print("\n==============================")
    print("TABLE:", table)
    print("==============================")

    print("Total rows:", len(df))
    print("Total columns:", len(df.columns))

    print("\nColumn names:")
    print(df.columns.tolist())

    print("\nMissing values:")
    print(df.isna().sum())

    print("\nBlank values:")
    print((df.astype("string").apply(
        lambda col: col.str.strip().eq("").sum()
    )))

    print("\nExact duplicate rows:", df.duplicated().sum())

    print("\nSample records:")
    print(df.head(5).to_string(index=False))
print("\n===== DATE AND NUMERIC PROFILE =====")

df = pd.read_sql_query(
    "SELECT * FROM stg_applicants", conn
)

for col in ["dob", "admission_date"]:
    print(f"\n{col} — sample distinct values:")
    print(df[col].drop_duplicates().head(15).to_list())

    parsed = pd.to_datetime(df[col], errors="coerce", format="mixed")
    print("Unparsed dates:", parsed.isna().sum())

print("\nEntry test marks data type:")
print(df["entry_test_marks"].dtype)

marks = pd.to_numeric(df["entry_test_marks"], errors="coerce")
print("Invalid numeric values:", marks.isna().sum())
print("Minimum marks:", marks.min())
print("Maximum marks:", marks.max())
conn.close()