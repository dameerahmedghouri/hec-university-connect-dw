# HEC University Connect — Integrated Medallion Data Warehouse (Neon / PostgreSQL)

Canonical, idempotent 3-layer Data Warehouse (`staging` → `clean` → `dw`) integrating all **24 operational tables × 5 universities** (KU, MUET, NED, NUST, QAU = 120 CSVs) across **Teams 01–10**.

## Architecture

| Schema | Role | Contents |
| :--- | :--- | :--- |
| `staging` | Raw ELT landing zone | 24 `stg_*` tables, all source columns as `TEXT` + `uni_code`, `source_file`, `loaded_at` |
| `clean` | Standardized & deduplicated layer | 24 typed tables, 8 reusable normalization functions, `etl_rejected_records`, `etl_audit_log` |
| `dw` | Star/ROLAP warehouse layer | 6 conformed shared dimensions, 8 domain dimensions, 11 fact tables, 1 bridge table, 5 analytical views |

## Files & Execution Order

1. [01_create_schemas_and_staging.sql](01_create_schemas_and_staging.sql) — creates `staging`, `clean`, `dw` schemas and raw staging DDL.
2. [02_load_staging.py](02_load_staging.py) — bulk-loads all 120 raw CSV files using PostgreSQL `COPY FROM STDIN`.
3. [03_clean_layer.sql](03_clean_layer.sql) — cleans casing, gender, cities, degrees, banks, semesters, mixed dates (`YYYY-MM-DD`, `DD/MM/YYYY`, `DD-Mon-YYYY`), formatted numerics (`PKR`, `,`, `%`, `hrs`, `citations`), deduplicates, caps out-of-range values with DQ flags, and logs quarantined rows.
4. [../dimensions/04_shared_dimensions.sql](../dimensions/04_shared_dimensions.sql) — single authoritative owner of shared dimensions (`dim_university`, `dim_date`, `dim_program`, `dim_faculty`, `dim_student`, `dim_applicant`).
5. [05_dw_model.sql](05_dw_model.sql) — domain dimensions, all 11 facts + `bridge_paper_author`, indexes, constraints, and 5 analytical views (`v_program_dashboard`, `v_fee_collection_summary`, `v_facility_ratios`, `v_alumni_employment_summary`, `v_university_executive_summary`).
6. [06_validation_tests.sql](06_validation_tests.sql) — 32 automated reconciliation, uniqueness, orphan FK, format, range, financial total, and view checks.

## How to Run

Ensure `.env` exists in the repo root (gitignored) with:

```env
DATABASE_URL="postgresql://<user>:<password>@<host>/<db>?sslmode=require"
```

Then run the full pipeline:

```bash
.venv/bin/python core/integration/run_pipeline.py
```

## Key Source Data Findings & Resolutions

- **Unlinked Applicant vs Student IDs**: `applicants.csv` uses `APP-UNI-NNNNN` (2,600 unique; 2,000 admitted) while operational student tables use `UNI-YY-NNNNN` (2,000 unique). There is no cross-walk column in source CSVs, so `dw.dim_applicant` holds all 2,600 applicants (`dw.fact_admission`) and `dw.dim_student` holds the 2,000 operational students (enriched with `graduates.csv`), guaranteeing **0 fabricated mappings and 0 orphan FKs**.
- **Duplicate `BS-CS` program**: Excluded `BS-CS` (5 rows) as a repeat alias of `BSCS` with zero offerings/courses/applicants; logged to `clean.etl_rejected_records`.
- **Exact & business-key duplicates**: Logged and removed 25 duplicate applicants, 25 duplicate admission statuses, 5 duplicate faculty rows, and 556 duplicate `(student_id, course_code, semester)` exam attempts (keeping latest `exam_date` → **9,444** clean rows).
- **Out-of-range / missing measures**: 30 enrollments with `attendance_percent > 100` capped to 100 with `attendance_capped_flag`; 318 deduplicated exam rows flagged (`midterm > 30` capped to 30 with `midterm_capped_flag`, and/or blank finals stored as `NULL` with `final_absent_flag` and counted as `0` for `total_marks`/grading); 15 unique faculty rows (20 raw before dedup) with blank designations set to `'Unknown'` and `missing_designation_flag`; 40 publications missing `impact_factor` flagged via `missing_impact_factor_flag`; 213 scholarship awards exceeding program max flagged via `exceeds_program_max`.
- **Team folder conflicts preserved untouched**: No files inside `teams/` or `data/` were modified or deleted.
