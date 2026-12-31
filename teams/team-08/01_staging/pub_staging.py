import pandas as pd
from pathlib import Path

# Project folder
base_folder = Path(
    r"C:\Users\Dell\OneDrive\Desktop\DWH PUBLICATIONS"
)

# Original CSV files
source_files = [
    "publications.csv",
    "publications (1).csv",
    "publications (2).csv",
    "publications (3).csv",
    "publications (4).csv"
]

dataframes = []

# Load all CSV files
for file_name in source_files:

    file_path = base_folder / file_name

    df = pd.read_csv(file_path, dtype=str)

    print("Loaded:", file_name)
    print("Rows:", len(df))

    dataframes.append(df)

# Combine all files
staging_data = pd.concat(
    dataframes,
    ignore_index=True
)

# Save staging data
staging_path = base_folder / "publications_staging.csv"

staging_data.to_csv(
    staging_path,
    index=False
)

print("\nSTAGING COMPLETED SUCCESSFULLY!")
print("Total Records:", len(staging_data))
print("Staging File:", staging_path)