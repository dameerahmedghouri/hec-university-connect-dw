# Team 02 Documentation

> **Historical team-level profile and local test report.** The counts and
> DuckDB/BigQuery references below describe the original submission workflow,
> not Neon execution or current production validation. The integrated
> PostgreSQL runbook is [INTEGRATION_FLOW.md](../../../INTEGRATION_FLOW.md);
> use the core shared `staging` → `clean` → `dw` pipeline for release runs.
> Team 09/10 integration is managed by Core Team member
> **[Name / GitHub Handle]**.

Source: `data/universities/<code>/programs.csv` and
`university_programs.csv`, discovered from the available raw folders. The
counts below describe the historical sample files only.

## 1. Source audit

| File | Rows per university | Total |
|---|---|---|
| programs.csv | 9 | 45 |
| university_programs.csv | 30 | 150 |

- No blank values and no fully duplicated rows in any file.
- `uni_code + program_code + year` is unique; every `program_code` in `university_programs` exists in `programs`.
- `enrolled_count` never exceeds `seats`. Years covered: 2022 to 2026.

### Data quality issues

| # | Issue | Handling |
|---|---|---|
| 1 | `total_credit_hours` has a `hrs` suffix in 12 of 45 rows (for example `136 hrs`) | Suffix removed, stored as integer |
| 2 | `BS-CS` ("B.S. Computer Science") repeats `BSCS` in every university and has no offerings | Excluded from clean layer (5 rows). Kept in staging |
| 3 | `MSCS` and `MBA` have no rows in `university_programs` | Kept in `dim_program`, no facts |
| 4 | Source files have no university column | `uni_code` added from the folder name |

## 2. Pipeline (ELT, raw data never modified)

| Step | File | Output |
|---|---|---|
| Staging | `01_staging/01_stg_load_raw.py`, `01_stg_tables.sql` | `t02_stg.stg_programs` (45), `t02_stg.stg_university_programs` (150), all STRING |
| Cleaning | `02_clean/02_clean_programs.sql` | `t02_dev.clean_programs` (40), `t02_dev.clean_university_programs` (150) |
| Model | `03_model/03_dim_program.sql`, `03_fact_program_offering.sql` | `dim_program` (40), `fact_program_offering` (150) |
| Tests | `04_tests/04_test_program_model.sql` | 7 queries, all return 0 |
| Dashboard | Historical local view output | Not part of the current shared `dw` model; use `fact_program_offering` for Power BI |

Cleaning applied: `TRIM`, upper case for codes, `hrs` removed, numeric columns cast to INT64.

## 3. Data dictionary

### dim_program (grain: one row per program per university)

| Column | Type | Description |
|---|---|---|
| program_key | INT64 | Surrogate key |
| uni_code | STRING | Natural key derived from source folder metadata |
| program_id | STRING | Program code from source (for example BSCS) |
| program_title | STRING | Program name |
| department | STRING | Department |
| school_name | STRING | School or faculty |
| degree_level | STRING | BS or MS |
| duration_years | INT64 | Program duration in years |
| total_credit_hours | INT64 | Total credit hours |
| is_current | BOOL | Historical Team 02 schema used `TRUE`; canonical Neon `dw.dim_program` now keeps SCD Type 2 versions and current-row flags |

### fact_program_offering (grain: one row per university, program and year)

| Column | Type | Description |
|---|---|---|
| program_key | INT64 | FK to dim_program |
| uni_code | STRING | University |
| year | INT64 | Academic year (2022 to 2026) |
| seats | INT64 | Seats available |
| enrolled_count | INT64 | Students enrolled |
| courses_offered | INT64 | Courses offered |

## 4. Validation tests (all returned 0 failed rows)

| Test | Result |
|---|---|
| dim_key_unique_not_null | 0 |
| dim_grain_unique | 0 |
| fact_grain_unique | 0 |
| fact_no_orphans | 0 |
| measures_valid | 0 |
| uni_code_valid | 0 |
| fact_matches_source | 0 |

## 5. Dashboard

Historical Looker Studio screenshots used `v_program_dashboard` output. This
view is not loaded or used in Power BI; use the base `fact_program_offering`
table for Power BI measures. SQL view definitions and cleanup are separate
from this Power BI configuration.
The branch's PBIX remains a historical sample; the primary Neon model is
built from the 23 `dw` base tables.
Totals: 12,080 seats, 11,038 enrolled, utilization 91.37%.
Visuals: three scorecards, university wise column chart, year wise line chart, program wise utilization bar chart, filters for `uni_code` and `year`.

## 6. Limitations

- Team 02's BigQuery/SQLite/DuckDB SQL and local runners are isolated
  historical/reference artifacts, not part of the Neon PostgreSQL runtime.
- SQL was executed locally in DuckDB with the same table names. It has not yet been run in BigQuery (`t02_stg`, `t02_dev`), so BigQuery results are not claimed.
- The PRD also lists `program_mode`, discipline, accreditation and SCD2 date columns for `dim_program`. They are not in the source data and were not invented.
- `fact_program_offering` stores `year` only. No `date_key` was created because the source has no dates.
- The BS-CS exclusion is a Team 02 decision and should be confirmed by the Core Team.
