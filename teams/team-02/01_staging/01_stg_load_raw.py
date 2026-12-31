"""Team 02 staging: combine discovered raw program CSVs (no cleaning)."""
from pathlib import Path

import pandas as pd

REPO = Path(__file__).resolve().parents[3]
SOURCE = REPO / "data" / "universities"
SOURCE_ROOTS = [
    SOURCE,
    *(REPO / "teams").glob("team*/data/raw"),
]
OUTPUT = REPO.parent / "team02_output" / "staging"  # outside the repo, never committed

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
        for root in SOURCE_ROOTS:
            if not root.is_dir():
                continue
            for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
                path = source_dir / f"{table}.csv"
                if not path.is_file():
                    continue
                df = read_raw(path)
                if list(df.columns) != columns:
                    raise ValueError(f"Unexpected columns in {path}: {list(df.columns)}")
                uni_code = source_dir.name.strip().upper()
                print(f"{uni_code:5} {table:20} rows={len(df)}")
                df.insert(0, "uni_code", uni_code)
                df["source_file"] = path.relative_to(REPO).as_posix()
                frames.append(df)

        if not frames:
            raise FileNotFoundError(f"No {table}.csv files found in discovered source folders")

        staged = pd.concat(frames, ignore_index=True)
        out_file = OUTPUT / f"stg_{table}.csv"
        staged.to_csv(out_file, index=False, encoding="utf-8")

        # Verify: saved file must be identical to what was read
        pd.testing.assert_frame_equal(read_raw(out_file), staged)
        print(f"OK    stg_{table}: {len(staged)} rows -> {out_file}\n")


if __name__ == "__main__":
    main()
