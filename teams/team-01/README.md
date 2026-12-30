# Team 01 — Students & Admissions

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/applicants.csv`
- `data/universities/<UNI>/admission_status.csv`

## Owned Warehouse Objects
- `dw.dim_student (shared)`
- `dw.fact_admission (2,600 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_student (2,000 rows — built by Core from operational student_ids)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Standardized SQLite syntax to PostgreSQL 18; removed broken clean_applicants_v4 refs; excluded misplaced Team 02 program SQL files; applicant demographics stored on dw.fact_admission.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
