import sqlite3
import pandas as pd

# Connect to database
conn = sqlite3.connect("hec_data_warehouse.db")

# 1. Show all Staging Tables
tables = pd.read_sql("SELECT name FROM sqlite_master WHERE type='table';", conn)
print("--- STAGING TABLES LIST ---")
print(tables)
print("\n" + "="*40 + "\n")

# 2. Show sample data from stg_applicants
print("--- STG_APPLICANTS DATA (First 5 Rows) ---")
df_app = pd.read_sql("SELECT * FROM stg_applicants LIMIT 5;", conn)
print(df_app)
print("\n" + "="*40 + "\n")

# 3. Show sample data from stg_admission_status
print("--- STG_ADMISSION_STATUS DATA (First 5 Rows) ---")
df_status = pd.read_sql("SELECT * FROM stg_admission_status LIMIT 5;", conn)
print(df_status)

conn.close()





from pathlib import Path

import pandas as pd

repo = Path(__file__).resolve().parents[3]
source_roots = [
    repo / 'data' / 'universities',
    *(repo / 'teams').glob('team*/data/raw'),
]
target_files = ['applicants.csv', 'admission_status.csv']

inventory_list = []

print("--- HEC University Data Warehouse: Source Files Inventory ---")

for root in source_roots:
    if not root.is_dir():
        continue
    for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
        for file_name in target_files:
            file_path = source_dir / file_name

            if file_path.is_file():
            # Reading CSV file to count rows and columns
                df = pd.read_csv(file_path, low_memory=False)
                row_count = len(df)
                col_count = len(df.columns)
                columns_name = ", ".join(df.columns[:5])

                print(f"Uni: {source_dir.name} | File: {file_name} | Rows: {row_count} | Columns: {col_count}")
                inventory_list.append({
                    'University': source_dir.name,
                    'File Name': file_name,
                    'Row Count': row_count,
                    'Column Count': col_count,
                    'Sample Columns': columns_name
                })

# Saving inventory report as a CSV file
inventory_df = pd.DataFrame(inventory_list)
inventory_df.to_csv('source_files_inventory_report.csv', index=False)
print("\nInventory report successfully saved as 'source_files_inventory_report.csv'!")




import sqlite3

# Connecting to the SQLite database
conn = sqlite3.connect('hec_data_warehouse.db')
cursor = conn.cursor()

# Counting total rows in the staging tables
cursor.execute("SELECT COUNT(*) FROM stg_applicants")
stg_applicants_count = cursor.fetchone()[0]

cursor.execute("SELECT COUNT(*) FROM stg_admission_status")
stg_admission_count = cursor.fetchone()[0]

print("--- SOURCE VS STAGING ROW-COUNT REPORT ---")
print(f"Applicants CSV Total Expected: 2625 | Staging Table Count: {stg_applicants_count}")
print(f"Admission Status CSV Total Expected: 2625 | Staging Table Count: {stg_admission_count}")

if stg_applicants_count == 2625 and stg_admission_count == 2625:
    print("\n✅ MATCH SUCCESSFUL: Raw source files and staging database tables match perfectly!")
else:
    print("\n⚠️ MISMATCH DETECTED: Row counts do not match!")

conn.close()