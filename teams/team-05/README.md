# Team 05 — Exams & Grades

Standardized for the **HEC University Connect** 3-layer Medallion Data Warehouse (`staging` → `clean` → `dw`) on **Neon PostgreSQL 18**.

For the current integrated runbook and release status, see [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Counts below describe the prototype sample, not operational limits or fixed assertions.

## Source Data (Single Source of Truth)
- `data/universities/<UNI>/exam_marks.csv`
- `data/universities/<UNI>/grade_scale.csv`

## Owned Warehouse Objects
- `dw.dim_grade (10 grades)`
- `dw.fact_exam_result (9,444 rows)`

## Shared Dimensions Protected (Owned by Core)
- `dim_student`
- `dim_program`
- `dim_university`
- `dim_date (read-only)`

## Canonical PostgreSQL Files
- [01_staging/01_staging.sql](01_staging/01_staging.sql) — Raw `TEXT` staging DDL (`IF NOT EXISTS`)
- [02_clean/02_clean.sql](02_clean/02_clean.sql) — Cleaning, normalization, deduplication, DQ flags
- [03_model/03_dw.sql](03_model/03_dw.sql) — Team dimensions, facts, bridge, and views
- [04_tests/04_tests.sql](04_tests/04_tests.sql) — Row count, grain, range, and orphan FK tests

## Integration Notes
- Fixed assigment_marks typo -> assignment_marks; added missing PostgreSQL 02_clean.sql; deduplicated 556 duplicate (student,course,semester) attempts keeping latest exam_date; capped midterm>30 and flagged blank finals.
## Run Full Warehouse Pipeline
```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```
