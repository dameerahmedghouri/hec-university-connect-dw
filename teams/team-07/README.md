# Team 07 — Scholarships

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/scholarship_programs.csv`
- `data/universities/<UNI>/scholarship_awards.csv`

## Owned Warehouse Objects
- `dw.dim_scholarship (8 programs)`
- `dw.fact_scholarship_award (750 rows)`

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
- The shared dimensions are Core-owned. The legacy `03_model/03_model.sql` still contains shared-dimension drops and must not be run against the shared warehouse until corrected or isolated. The current domain contract uses `dim_scholarship`, stores award status on the fact, and preserves the `exceeds_program_max` DQ flag.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
