# Team 02 — Academic Programs

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/programs.csv`
- `data/universities/<UNI>/university_programs.csv`

## Owned Warehouse Objects
- `dw.dim_program (shared)`
- `dw.fact_program_offering (150 rows)`
- `dw.v_program_dashboard (view)`

## Shared Dimensions Protected (Owned by Core)
- `dim_program (8 canonical programs — built by Core; BS-CS excluded)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Converted BigQuery syntax (INT64, CREATE OR REPLACE TABLE) to PostgreSQL 18; preserved BS-CS exclusion rule; synced updated dashboard.png from team-02.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
