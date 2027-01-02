# Team 10 — Alumni & Employment

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Team 10 integration is managed by Core Team member **[Name / GitHub Handle]** on canonical branch `origin/team-10`. The extra `origin/team-10-alumni-employment` branch is deprecated. Counts below describe the sample batch, not live requirements.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/employers.csv`
- `data/universities/<UNI>/graduates.csv`
- `data/universities/<UNI>/employment_survey.csv`

## Owned Warehouse Objects
- `dw.dim_employer (11 employers incl. E000)`
- `dw.fact_alumni_placement (1,200 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_student`
- `dim_university`
- `dim_date (read-only)`

## Team SQL Artifacts
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team facts and indexes; Power BI measures use base tables
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Power BI Report
- [Download the Power BI report](dashboard/datawarehouse.pbix) from the dashboard folder.

## Integration Notes
- The core warehouse is the production PostgreSQL path. Team 10's BigQuery/SQLite SQL and local rehearsal runner are isolated historical/reference artifacts, not part of the Neon runtime. Cleaning standardizes formatted salary values and employment status.
- Original team submission notes preserved in [docs/ORIGINAL_SUBMISSION_README.md](docs/ORIGINAL_SUBMISSION_README.md).

## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
