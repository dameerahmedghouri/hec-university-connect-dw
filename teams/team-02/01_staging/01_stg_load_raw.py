"""Team 02 staging: combine raw program CSVs of 5 universities (no cleaning)."""
from pathlib import Path

import pandas as pd

REPO = Path(__file__).resolve().parents[3]
SOURCE = REPO / "data" / "universities"
OUTPUT = REPO.parent / "team02_output" / "staging"  # outside the repo, never committed

UNIVERSITIES = ["MUET", "KU", "QAU", "NUST", "NED"]
TABLES = {
    "programs": ["program_code", "program_name", "department", "school_name",
                 "degree_level", "duration_years", "total_credit_hours"],
    "university_programs": ["program_code", "year", "seats",
                            "enrolled_count", "courses_offered"],
}


def read_raw(path):
    # Everything stays text, exactly as it is in the source file
    return pd.read_csv(path, dtype=str, keep_default_na=False, encoding="utf-8-sig")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for table, columns in TABLES.items():
        frames = []
        for uni in UNIVERSITIES:
            path = SOURCE / uni / f"{table}.csv"
            df = read_raw(path)
            if list(df.columns) != columns:
                raise ValueError(f"Unexpected columns in {path}: {list(df.columns)}")
            print(f"{uni:5} {table:20} rows={len(df)}")
            df.insert(0, "uni_code", uni)  # lineage: source folder
            df["source_file"] = f"data/universities/{uni}/{table}.csv"
            frames.append(df)

        staged = pd.concat(frames, ignore_index=True)
        out_file = OUTPUT / f"stg_{table}.csv"
        staged.to_csv(out_file, index=False, encoding="utf-8")

        # Verify: saved file must be identical to what was read
        pd.testing.assert_frame_equal(read_raw(out_file), staged)
        print(f"OK    stg_{table}: {len(staged)} rows -> {out_file}\n")


if __name__ == "__main__":
    main()
