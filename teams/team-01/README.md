# Team 01 — Students & Admissions

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions. Historical SQLite notes are not current production instructions.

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
- The canonical core pipeline is PostgreSQL. Historical SQLite syntax and broken `clean_applicants_v4` references are not production objects; applicant demographics are stored on `dw.fact_admission`.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
