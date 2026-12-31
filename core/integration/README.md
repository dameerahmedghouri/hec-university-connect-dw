# HEC University Connect — Integrated Medallion Data Warehouse (Neon / PostgreSQL)

Canonical production candidate 3-layer Data Warehouse (`staging` → `clean` → `dw`) for
university datasets discovered under the raw source roots across **Core + Teams
01–10**. University count and source-file count are data-driven.

See the root [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md) for the HEC
reviewer runbook, team ownership, Power BI connection, and release status. The
pending core SQL changes remove shared-dimension table drops and use
persistent DDL/upserts. Neon-backed recurring execution still requires
end-to-end verification; Team 01 and Team 07 legacy scripts with shared
dimension drops are not part of the production run order.

## Architecture (Exact Official 23-Table DW Spec)

| Schema | Role | Contents |
| :--- | :--- | :--- |
| `staging` | Raw ELT landing zone | Domain `stg_*` tables, all source columns as `TEXT` + `uni_code`, `source_file`, `loaded_at`; file-hash manifest |
| `clean` | Standardized & deduplicated layer | 24 typed tables, 8 reusable normalization functions, `etl_rejected_records`, `etl_audit_log` |
| `dw` | Star/ROLAP warehouse layer | **12 dimensions + 10 fact tables + 1 bridge = 23 base tables**; no presentation views |

### Exact `dw` Table Inventory (23 Base Tables)

| Owner | Dimensions (12) | Facts (10) | Bridge (1) |
| :--- | :--- | :--- | :--- |
| Core | `dim_university`, `dim_date` | — | — |
| Team 01 | `dim_student` | `fact_admission` | — |
| Team 02 | `dim_program` | `fact_program_offering` | — |
| Team 03 | `dim_faculty` | `fact_faculty_year` | — |
| Team 04 | `dim_course` | `fact_enrollment` | — |
| Team 05 | `dim_grade` | `fact_exam_result` | — |
| Team 06 | `dim_fee_type` | `fact_fee_payment` | — |
| Team 07 | `dim_scholarship` | `fact_scholarship_award` | — |
| Team 08 | `dim_journal` | `fact_publication` | `bridge_paper_author` |
| Team 09 | `dim_facility_type` | `fact_facility_snapshot` | — |
| Team 10 | `dim_employer` | `fact_alumni_placement` | — |
| Cross-domain | — | — | — |

Team 09 and Team 10 integration owner: **[Name / GitHub Handle]** (new Core
Team member). Canonical refs: `origin/team-09` and `origin/team-10`;
`origin/team-10-alumni-employment` is deprecated.

## Files & Execution Order

1. [01_create_schemas_and_staging.sql](01_create_schemas_and_staging.sql) — creates `staging`, `clean`, `dw` schemas and raw staging DDL.
2. `00_remove_dw_reporting_views.sql` — optional, separately approved legacy cleanup migration. It is **not** part of the routine pipeline; views are SQL-only/optional and are not Power BI dependencies.
3. [02_load_staging.py](02_load_staging.py) — discovers university folders and batch-loads new/changed CSVs with PostgreSQL `COPY FROM STDIN`.
4. [03_clean_layer.sql](03_clean_layer.sql) — cleans casing, gender, cities, degrees, banks, semesters, mixed dates (`YYYY-MM-DD`, `DD/MM/YYYY`, `DD-Mon-YYYY`), formatted numerics (`PKR`, `,`, `%`, `hrs`, `citations`), deduplicates, caps out-of-range values with DQ flags, and logs quarantined rows.
5. [../dimensions/04_shared_dimensions.sql](../dimensions/04_shared_dimensions.sql) — upserts the conformed shared dimensions by natural key.
6. [05_dw_model.sql](05_dw_model.sql) — loads domain dimensions, facts, and `bridge_paper_author`; creates indexes and constraints.
7. [06_validation_tests.sql](06_validation_tests.sql) — automated checks for schema shape, source reconciliation, uniqueness, SCD validity, orphan FKs, formats, and ranges. University coverage is compared dynamically with source codes.
8. [07_scd_behavior_tests.sql](07_scd_behavior_tests.sql) — rollback-only checks for Type 1 overwrite, Type 2 expiry/new surrogate, Type 3 previous value, and rerun idempotence.

## Power BI model source

Build the primary Power BI model from the 23 `dw` base tables
(`dim_*`, `fact_*`, and `bridge_paper_author`) only. Do not load or use the six
named reporting views; excluding them has no negative effect on the star
schema and requires no SQL view changes. Hostel detail remains in
`clean.hostel_occupancy`, with no dedicated `dw` base table. See the
[Power BI KPI guide](../../docs/POWERBI_COMPLETE_KPIS_VERIFIED.pdf) for the
exact import inventory, relationship rules, role-playing dates, and measures.

## Dimension history

The 12-dimension SCD mapping, tracked attributes, Type 3 previous-value
columns, and effective-date policy are maintained in the root
[INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Type 2 lookups use natural
key plus event date; annual facts use December 31. Run the transactional
[SCD behavior tests](07_scd_behavior_tests.sql) after the data-quality suite.
The runner reports dimension inserted, updated, expired, and unchanged counts.

## How to Run

```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```

Current CSV batches land from `data/universities/<code>/`; team dataset drops
under `teams/team-*/data/raw/<code>/` are also discovered. Future portals,
SIS/ERP exports, HEC registries, and APIs/webhooks should use the same
`staging` → `clean` → `dw` contract. See [../../docs/LIVE_INGESTION.md](../../docs/LIVE_INGESTION.md).
Actual row totals vary by source batch. The row counts below are example
history, not live expectations or release limits. Local Team 09/10 runners and
Team 02/09/10 legacy BigQuery/SQLite SQL and local runners are isolated
reference artifacts, not part of the canonical Neon PostgreSQL runtime.

## Key Source Data Findings & Resolutions

- **Unlinked Applicant vs Student IDs**: `applicants.csv` uses `APP-UNI-NNNNN` (2,600 unique; 2,000 admitted) while operational student tables use `UNI-YY-NNNNN` (2,000 unique) with no cross-walk column. Applicant demographics are stored directly on `dw.fact_admission` and `dw.dim_student` holds the 2,000 operational students (enriched with `graduates.csv`), guaranteeing **exact 23-table spec, zero fabricated mappings, and zero orphan FKs**.
- **Duplicate `BS-CS` program**: Excluded `BS-CS` (5 rows) as a repeat alias of `BSCS` with zero offerings/courses/applicants; logged to `clean.etl_rejected_records`.
- **Exact & business-key duplicates**: Quarantined 25 duplicate applicants, 25 duplicate admission statuses, 5 duplicate faculty rows, and 556 duplicate `(student_id, course_code, semester)` exam attempts (latest `exam_date` retained → **9,444** clean rows).
- **Out-of-range / missing measures**: 30 enrollments with `attendance_percent > 100` capped to 100 with `attendance_capped_flag`; 318 deduplicated exam rows flagged (`midterm > 30` capped and/or blank finals treated as `NULL`/`final_absent_flag`, counted as `0` for `total_marks`/grading); 15 unique faculty rows (20 raw) with blank designations set to `'Unknown'` and `missing_designation_flag`; 40 publications missing `impact_factor` flagged; 213 scholarship awards exceeding program max flagged via `exceeds_program_max`.
