# Team 03 — Faculty Directory

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/faculty.csv`
- `data/universities/<UNI>/faculty_yearly.csv`

## Owned Warehouse Objects
- `dw.dim_faculty (shared)`
- `dw.fact_faculty_year (450 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_faculty (150 unique faculty — built by Core)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Consolidated patch-1..4 SQL scripts; standardized gender, Ph.D->PhD, PKR salary parsing, duplicate faculty_id removal (5 rows), blank designations flagged as Unknown (15 rows).
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
