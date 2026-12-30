# Team 06 — Tuition Fees

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/fee_types.csv`
- `data/universities/<UNI>/fee_challans.csv`
- `data/universities/<UNI>/bank_payments.csv`

## Owned Warehouse Objects
- `dw.dim_fee_type (6 types)`
- `dw.fact_fee_payment (6,000 rows)`
- `dw.v_fee_collection_summary (view)`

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
- Consolidated patch-1..4 SQL scripts; left-joined bank payments to challans preserving unpaid vouchers; standardized bank names (HBL/NBP/UBL/ABL/Meezan) and stripped commas.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
