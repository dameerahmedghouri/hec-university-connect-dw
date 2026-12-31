"""Batch-load discovered raw university CSV files into the staging schema.

Uses PostgreSQL COPY FROM STDIN for fast, faithful ELT ingestion.
"""

from __future__ import annotations

import csv
import hashlib
import io
import os
from pathlib import Path

import psycopg
from dotenv import load_dotenv

REPO_ROOT = Path(__file__).resolve().parents[2]
SOURCE_ROOTS = [
    REPO_ROOT / "data" / "universities",
    *(REPO_ROOT / "teams").glob("team-*/data/raw"),
    *(REPO_ROOT / "teams").glob("team_*/data/raw"),
]

# (table_name, csv_filename, ordered_csv_columns)
TABLES: list[tuple[str, str, list[str]]] = [
    ("stg_university_metadata", "university.csv", [
        "university_name", "city", "province",
    ]),
    ("stg_applicants", "applicants.csv", [
        "applicant_id", "name", "gender", "dob", "home_city",
        "home_province", "home_area_type", "program_code",
        "entry_test_marks", "admission_date",
    ]),
    ("stg_admission_status", "admission_status.csv", [
        "applicant_id", "status", "merit_no",
    ]),
    ("stg_programs", "programs.csv", [
        "program_code", "program_name", "department", "school_name",
        "degree_level", "duration_years", "total_credit_hours",
    ]),
    ("stg_university_programs", "university_programs.csv", [
        "program_code", "year", "seats", "enrolled_count", "courses_offered",
    ]),
    ("stg_faculty", "faculty.csv", [
        "faculty_id", "name", "gender", "highest_degree",
        "designation", "department", "joining_date", "current_salary",
    ]),
    ("stg_faculty_yearly", "faculty_yearly.csv", [
        "faculty_year_id", "faculty_id", "year",
        "salary_pkr", "courses_taught", "years_experience",
    ]),
    ("stg_course_sections", "course_sections.csv", [
        "section_id", "course_code", "course_name", "program_code",
        "credit_hours", "course_type", "semester_level", "faculty_id", "semester",
    ]),
    ("stg_enrollments", "enrollments.csv", [
        "enrollment_id", "student_id", "section_id",
        "attendance_percent", "enroll_date",
    ]),
    ("stg_exam_marks", "exam_marks.csv", [
        "result_id", "student_id", "course_code", "semester",
        "exam_date", "midterm", "final", "assignment",
    ]),
    ("stg_grade_scale", "grade_scale.csv", [
        "grade_code", "min_marks", "max_marks", "grade_points", "result_status",
    ]),
    ("stg_fee_types", "fee_types.csv", [
        "fee_type_id", "fee_type_name", "fee_category", "is_refundable_flag",
    ]),
    ("stg_fee_challans", "fee_challans.csv", [
        "challan_no", "student_id", "fee_type_id",
        "amount_due", "due_date", "semester",
    ]),
    ("stg_bank_payments", "bank_payments.csv", [
        "payment_id", "challan_no", "amount_paid", "payment_date", "bank",
    ]),
    ("stg_scholarship_programs", "scholarship_programs.csv", [
        "scholarship_id", "scholarship_name", "scholarship_type",
        "funder", "max_amount_pkr",
    ]),
    ("stg_scholarship_awards", "scholarship_awards.csv", [
        "award_id", "student_id", "scholarship_id",
        "amount_awarded", "award_date", "status",
    ]),
    ("stg_journals", "journals.csv", [
        "journal_id", "journal_name", "publisher", "country", "quartile",
    ]),
    ("stg_publications", "publications.csv", [
        "paper_id", "journal_id", "publication_date", "paper_title",
        "citations", "impact_factor", "author_count",
    ]),
    ("stg_paper_authors", "paper_authors.csv", [
        "paper_id", "faculty_id", "author_order",
    ]),
    ("stg_facility_types", "facility_types.csv", [
        "facility_type_id", "facility_type_name", "facility_group", "unit_name",
    ]),
    ("stg_facilities", "facilities.csv", [
        "snapshot_id", "facility_type_id", "year",
        "units_available", "capacity", "occupied",
    ]),
    ("stg_hostel_occupancy", "hostel_occupancy.csv", [
        "year", "hostel_name", "rooms", "capacity", "students_living",
    ]),
    ("stg_employers", "employers.csv", [
        "employer_id", "employer_name", "industry", "city", "employer_size",
    ]),
    ("stg_graduates", "graduates.csv", [
        "student_id", "graduation_year", "final_cgpa",
    ]),
    ("stg_employment_survey", "employment_survey.csv", [
        "placement_id", "student_id", "employer_id", "job_start_date",
        "start_salary", "months_to_job", "status",
    ]),
]


def discover_sources() -> list[tuple[str, Path]]:
    """Find source folders and derive their university code from the folder name."""
    expected_files = {filename for _, filename, _ in TABLES}
    sources: list[tuple[str, Path]] = []
    for root in SOURCE_ROOTS:
        if not root.is_dir():
            continue
        for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
            if any((source_dir / filename).is_file() for filename in expected_files):
                uni_code = source_dir.name.strip().upper()
                if not uni_code:
                    raise ValueError(f"University source folder has no code: {source_dir}")
                sources.append((uni_code, source_dir))
    if not sources:
        roots = ", ".join(str(root) for root in SOURCE_ROOTS)
        raise FileNotFoundError(f"No university CSV source folders found under: {roots}")
    return sources


def load_all_staging(conn: psycopg.Connection) -> dict[str, int]:
    """Append new files and transactionally replace changed files in staging."""
    counts: dict[str, int] = {}
    sources = discover_sources()
    inserted_by_table: dict[str, int] = {}
    with conn.transaction():
        with conn.cursor() as cur:
            cur.execute("""
                CREATE TABLE IF NOT EXISTS staging.etl_file_manifest (
                    source_file TEXT PRIMARY KEY,
                    content_sha256 TEXT NOT NULL,
                    loaded_at TIMESTAMPTZ NOT NULL DEFAULT now()
                );
            """)
            for table_name, csv_file, cols in TABLES:
                inserted_rows = 0
                col_list = ", ".join(["uni_code", "source_file", *cols])
                copy_sql = (
                    f"COPY staging.{table_name} ({col_list}) "
                    "FROM STDIN WITH (FORMAT csv)"
                )
                for uni_code, source_dir in sources:
                    path = source_dir / csv_file
                    if not path.is_file():
                        continue

                    rel_path = path.relative_to(REPO_ROOT).as_posix()
                    contents = path.read_bytes()
                    digest = hashlib.sha256(contents).hexdigest()
                    cur.execute(
                        "SELECT content_sha256 FROM staging.etl_file_manifest "
                        "WHERE source_file = %s",
                        (rel_path,),
                    )
                    previous = cur.fetchone()
                    if previous is not None and previous[0] == digest:
                        continue

                    text = contents.decode("utf-8-sig")
                    reader = csv.DictReader(io.StringIO(text, newline=""))
                    if reader.fieldnames != cols:
                        raise ValueError(
                            f"Header mismatch in {rel_path}: "
                            f"expected {cols}, got {reader.fieldnames}"
                        )

                    buf = io.StringIO()
                    writer = csv.writer(buf, lineterminator="\n")
                    row_count = 0
                    for row in reader:
                        writer.writerow([uni_code, rel_path, *[row[c] for c in cols]])
                        row_count += 1

                    cur.execute(
                        f"DELETE FROM staging.{table_name} WHERE source_file = %s",
                        (rel_path,),
                    )
                    buf.seek(0)
                    with cur.copy(copy_sql) as copy:
                        copy.write(buf.getvalue())
                    cur.execute(
                        """
                        INSERT INTO staging.etl_file_manifest
                            (source_file, content_sha256, loaded_at)
                        VALUES (%s, %s, now())
                        ON CONFLICT (source_file) DO UPDATE
                        SET content_sha256 = EXCLUDED.content_sha256,
                            loaded_at = EXCLUDED.loaded_at
                        """,
                        (rel_path, digest),
                    )
                    inserted_rows += row_count

                cur.execute(f"SELECT count(*) FROM staging.{table_name}")
                total_rows = cur.fetchone()[0]
                counts[table_name] = total_rows
                inserted_by_table[table_name] = inserted_rows

    for table_name, total_rows in counts.items():
        print(
            f"  staging.{table_name:<26s} "
            f"{total_rows:>7,d} rows ({inserted_by_table[table_name]:,} new/changed)"
        )
    return counts


def main() -> None:
    load_dotenv(REPO_ROOT / ".env")
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise SystemExit("DATABASE_URL is not set. Add it to .env or environment.")

    with psycopg.connect(database_url) as conn:
        print("Discovering raw university CSVs and loading staging batches...")
        counts = load_all_staging(conn)
        print(f"Done: {len(counts)} staging tables, {sum(counts.values()):,} stored rows.")


if __name__ == "__main__":
    main()
