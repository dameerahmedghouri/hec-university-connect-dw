import os, sqlite3, pandas as pd

conn = sqlite3.connect("hec_data_warehouse.db")
unis = ["MUET", "KU", "QAU", "NUST", "NED"]
files = ["applicants.csv", "admission_status.csv"]

for file in files:
    dfs = []
    for u in unis:
        path = os.path.join("data", "universities", u, file)
        if os.path.exists(path):
            df = pd.read_csv(path)
            df["university_code"] = u
            dfs.append(df)
    pd.concat(dfs).to_sql(f"stg_{file.replace('.csv','')}", conn, if_exists="replace", index=False)

conn.close()
print("Data loaded successfully!")