# Team 08 — Research & Publications

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/journals.csv`
- `data/universities/<UNI>/publications.csv`
- `data/universities/<UNI>/paper_authors.csv`

## Owned Warehouse Objects
- `dw.dim_journal (10 journals)`
- `dw.fact_publication (800 rows)`
- `dw.bridge_paper_author (1,631 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_university`
- `dim_faculty`
- `dim_date (read-only)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Consolidated journal & publication Python scripts into proper subfolders (removed duplicate patch branches); added canonical PostgreSQL 01..04 SQL; stripped ' citations' text and flagged 40 missing impact factors.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
