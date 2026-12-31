# Team 02 — Academic Programs

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions. Team 09/10 integration is managed by Core Team member **[Name / GitHub Handle]**.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/programs.csv`
- `data/universities/<UNI>/university_programs.csv`

## Owned Warehouse Objects
- `dw.dim_program (shared)`
- `dw.fact_program_offering (150 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_program (8 canonical programs — built by Core; BS-CS excluded)`

## Team SQL Artifacts
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team facts and indexes; Power BI measures use base tables
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- The core production pipeline is PostgreSQL and preserves the documented BS-CS clean-layer rule. Some standalone legacy files still contain BigQuery syntax and are reference-only until converted and validated; do not infer that every file in this folder is PostgreSQL-ready.
- Team 02 BigQuery/SQLite/DuckDB SQL and local scripts are isolated historical/reference artifacts, not part of the Neon PostgreSQL runtime. Only `core/integration/run_pipeline.py` is the integrated execution path.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
