# Team 10 — Alumni & Employment

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/employers.csv`
- `data/universities/<UNI>/graduates.csv`
- `data/universities/<UNI>/employment_survey.csv`

## Owned Warehouse Objects
- `dw.dim_employer (11 employers incl. E000)`
- `dw.fact_alumni_placement (1,200 rows)`
- `dw.v_alumni_employment_summary (view)`

## Shared Dimensions Protected (Owned by Core)
- `dim_student`
- `dim_university`
- `dim_date (read-only)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Merged alumni DW, dashboard, tests, and guide from origin/team-10; stripped PKR & commas from start_salary; normalized Job/employed->Employed and Not Employed/Unemployed->Unemployed.
- Original team submission notes preserved in [docs/ORIGINAL_SUBMISSION_README.md](docs/ORIGINAL_SUBMISSION_README.md).

## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
