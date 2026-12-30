# Team 09 — Campus & Hostels

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/facility_types.csv`
- `data/universities/<UNI>/facilities.csv`
- `data/universities/<UNI>/hostel_occupancy.csv`

## Owned Warehouse Objects
- `dw.dim_facility_type (8 types)`
- `dw.fact_facility_snapshot (160 rows)`
- `dw.v_facility_ratios (view)`
- `dw.v_hostel_occupancy (view)`

## Shared Dimensions Protected (Owned by Core)
- `dim_university (read-only)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Merged full campus DW, validation, and offline animated dashboard from origin/team-09; kept exact 23-table spec by exposing hostel occupancy via dw.v_hostel_occupancy view.
- Original team submission notes preserved in [docs/ORIGINAL_SUBMISSION_README.md](docs/ORIGINAL_SUBMISSION_README.md).

## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
