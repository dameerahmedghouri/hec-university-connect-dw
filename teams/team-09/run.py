"""Run a local SQL rehearsal or generate one BigQuery GoogleSQL script."""
import argparse
import csv
import json
import re
import sqlite3
from pathlib import Path

TEAM = Path(__file__).resolve().parent
REPO = TEAM.parents[1]
SOURCE_ROOTS = [
    REPO / "data" / "universities",
    *(REPO / "teams").glob("team-*/data/raw"),
    *(REPO / "teams").glob("team_*/data/raw"),
]
TABLES = {
    "facility_types": "facility_type_id facility_type_name facility_group unit_name",
    "facilities": "snapshot_id facility_type_id year units_available capacity occupied",
    "hostel_occupancy": "year hostel_name rooms capacity students_living",
}


def read_sources():
    raw = {}
    for table, fields in TABLES.items():
        raw[table] = []
        discovered_files = []
        for root in SOURCE_ROOTS:
            if not root.is_dir():
                continue
            for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
                path = source_dir / (table + ".csv")
                if path.is_file():
                    discovered_files.append((source_dir.name.strip().upper(), path))
        for uni_code, path in discovered_files:
            with path.open(encoding="utf-8-sig", newline="") as stream:
                reader = csv.reader(stream, strict=True)
                if next(reader) != fields.split():
                    raise ValueError(f"Unexpected columns in {path}")
                rows = list(reader)
            if any(len(row) != len(fields.split()) for row in rows):
                raise ValueError(f"Unexpected row width in {path}")
            raw[table].extend((uni_code, *row) for row in rows)
        if not discovered_files:
            raise FileNotFoundError(f"No {table}.csv files found under configured source roots")
    return raw


def scripts():
    rehearsal_scripts = {
        "01_stg_campus.sql",
        "02_clean_campus.sql",
        "03_dim_facility_type.sql",
        "03_fact_facility_snapshot.sql",
        "04_test_campus.sql",
    }
    return [
        path.read_text(encoding="utf-8")
        for path in sorted(TEAM.glob("[0-9]*/*.sql"))
        if path.name in rehearsal_scripts
    ]


def bigquery(raw):
    staging, *steps = scripts()
    yield staging
    for table, rows in raw.items():
        values = ["(" + ", ".join(json.dumps(v, ensure_ascii=False) for v in row) + ")"
                  for row in rows]
        yield f"INSERT INTO t09_stg.{table} VALUES\n" + ",\n".join(values) + ";"
    yield from steps


def integer(value):
    if value is None or not re.fullmatch(r"[+-]?[0-9]+", value):
        return None
    n = int(value)
    return n if -(2**63) <= n < 2**63 else None


def local(raw):
    # Translate only the GoogleSQL features used here. Preserve raw text affinity.
    db = sqlite3.connect(":memory:")
    db.create_function("as_int", 1, integer)
    db.create_function("safe_divide", 2, lambda a, b: a / b if b else None)
    checks = 0
    for index, sql in enumerate(scripts()):
        sql = re.sub(r"--[^\n]*", "", sql)
        sql = re.sub(r"CREATE SCHEMA[^;]+;", "", sql)
        sql = sql.replace("CREATE OR REPLACE", "CREATE").replace(" STRING", " TEXT")
        sql = sql.replace(" CASCADE", "")
        sql = re.sub(r"(t09_stg|t09_dev)\.", r"\1_", sql)
        sql = re.sub(r"SAFE_CAST\((TRIM\(\w+\)) AS INT64\)", r"as_int(\1)", sql)
        for statement in filter(None, map(str.strip, sql.split(";"))):
            if statement.startswith("ASSERT "):
                condition, label = statement[7:].rsplit("\nAS ", 1)
                if not db.execute("SELECT " + condition).fetchone()[0]:
                    raise ValueError(label)
                checks += 1
            else:
                db.execute(statement)
        if index == 0:
            for table, rows in raw.items():
                params = ",".join("?" for _ in rows[0])
                db.executemany(f"INSERT INTO t09_stg_{table} VALUES ({params})", rows)
    print(f"Passed {checks} local SQL checks")
    return db


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bigquery", type=Path, help="Write GoogleSQL to a new file")
    args = parser.parse_args()
    sources = read_sources()
    connection = local(sources)
    for row in connection.execute("SELECT * FROM t09_dev_v_hostel_ratios ORDER BY year DESC, uni_code"):
        print(*row[:-1], f"{row[-1]:.2%}" if row[-1] is not None else "N/A")
    if args.bigquery:
        with args.bigquery.open("x", encoding="utf-8") as output:
            output.write("\n".join(bigquery(sources)))
