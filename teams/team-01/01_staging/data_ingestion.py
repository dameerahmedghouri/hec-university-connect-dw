import sqlite3
from pathlib import Path

import pandas as pd

conn = sqlite3.connect("hec_data_warehouse.db")
repo = Path(__file__).resolve().parents[3]
source_roots = [
    repo / "data" / "universities",
    *(repo / "teams").glob("team*/data/raw"),
]
files = ["applicants.csv", "admission_status.csv"]

for file in files:
    dfs = []
    for root in source_roots:
        if not root.is_dir():
            continue
        for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
            path = source_dir / file
            if path.is_file():
                df = pd.read_csv(path)
                df["university_code"] = source_dir.name.strip().upper()
                dfs.append(df)
    if dfs:
        pd.concat(dfs, ignore_index=True).to_sql(
            f"stg_{file.replace('.csv','')}", conn, if_exists="replace", index=False
        )

conn.close()
print("Data loaded successfully!")