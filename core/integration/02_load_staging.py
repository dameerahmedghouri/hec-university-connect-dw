"""Bulk-load all 24 raw CSV tables from all 5 universities into staging schema.

Uses PostgreSQL COPY FROM STDIN for fast, faithful ELT ingestion.
"""

from __future__ import annotations

import csv
import io
import os
from pathlib import Path

import psycopg
from dotenv import load_dotenv

REPO_ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = REPO_ROOT / "data" / "universities"
UNIVERSITIES = ["KU", "MUET", "NED", "NUST", "QAU"]

# (table_name, csv_filename, ordered_csv_columns)
TABLES: list[tuple[str, str, list[str]]] = [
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


def load_all_staging(conn: psycopg.Connection) -> dict[str, int]:
    """Truncate and COPY all 120 university CSV files into staging."""
    counts: dict[str, int] = {}
    with conn.cursor() as cur:
        for table_name, csv_file, cols in TABLES:
            cur.execute(f"TRUNCATE TABLE staging.{table_name};")
            buf = io.StringIO()
            writer = csv.writer(buf, lineterminator="\n")
            expected_rows = 0

            for uni in UNIVERSITIES:
                path = DATA_DIR / uni / csv_file
                if not path.exists():
                    raise FileNotFoundError(f"Missing raw CSV: {path}")
                rel_path = path.relative_to(REPO_ROOT).as_posix()
                with path.open(newline="", encoding="utf-8-sig") as fh:
                    reader = csv.DictReader(fh)
                    if reader.fieldnames != cols:
                        raise ValueError(
                            f"Header mismatch in {rel_path}: "
                            f"expected {cols}, got {reader.fieldnames}"
                        )
                    for row in reader:
                        writer.writerow([uni, rel_path, *[row[c] for c in cols]])
                        expected_rows += 1

            buf.seek(0)
            col_list = ", ".join(["uni_code", "source_file", *cols])
            copy_sql = (
                f"COPY staging.{table_name} ({col_list}) "
                "FROM STDIN WITH (FORMAT csv)"
            )
            with cur.copy(copy_sql) as copy:
                copy.write(buf.getvalue())

            cur.execute(f"SELECT count(*) FROM staging.{table_name};")
            actual_rows = cur.fetchone()[0]
            if actual_rows != expected_rows:
                raise RuntimeError(
                    f"Row count mismatch for staging.{table_name}: "
                    f"expected {expected_rows}, loaded {actual_rows}"
                )
            counts[table_name] = actual_rows
            print(f"  loaded staging.{table_name:<26s} {actual_rows:>7,d} rows")

    conn.commit()
    return counts


def main() -> None:
    load_dotenv(REPO_ROOT / ".env")
    database_url = os.environ.get("DATABASE_URL")
    if not database_url:
        raise SystemExit("DATABASE_URL is not set. Add it to .env or environment.")

    with psycopg.connect(database_url) as conn:
        print("Loading raw CSVs into staging schema...")
        counts = load_all_staging(conn)
        print(f"Done: {len(counts)} tables, {sum(counts.values()):,} total rows.")


if __name__ == "__main__":
    main()
