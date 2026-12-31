# HEC University Connect — Integration Flow & Release Guide

## Executive summary

HEC University Connect is a cloud ROLAP warehouse hosted on Neon PostgreSQL.
Its production path is a single shared database with three schemas:

```text
CSV / institutional feed → staging → clean → dw → Power BI / SQL consumers
```

The current warehouse contract contains **23 base tables**: 12 dimensions
(including the five conformed dimensions `dim_university`, `dim_date`,
`dim_student`, `dim_program`, and `dim_faculty`), 10 facts, and the Team 08
`bridge_paper_author` bridge. The active `dw` contract contains no
presentation views; Power BI calculates reporting measures from these base
tables. The six `dw.v_*` summary definitions have been removed from the
pipeline; the one-time cleanup migration still must run against Neon. Actual
row counts vary with ingested source batches; the approximate
33,000-row figure is not a schema limit or a release assertion.

The schema does not cap the number of universities. Capacity is governed by
Neon storage, compute, connection limits, and operational service tier. A new
university is discovered through its source data and natural key, not by
changing DDL or adding a name to SQL.

> **Release status:** This pending integration commit removes shared-dimension
> `DROP TABLE` statements from the core `04_shared_dimensions.sql` path and
> uses persistent DDL/upserts. The change has local checks but has not been
> run against Neon. Team 07's legacy model and Team 01's standalone student
> dimension script still drop shared tables; keep them out of the production
> run order until safely fixed or isolated.

## Before and after integration

| Area | Fragmented submissions before integration | Current integrated contract / status |
|---|---|---|
| Team 01 | SQLite-oriented scripts; broken `clean_applicants_v4` references; missing canonical `03_model` and `04_tests` layers. | Canonical warehouse stages are PostgreSQL scripts in the core pipeline. The old SQLite references are historical, not the production database path. |
| Team 02 | BigQuery syntax such as `CREATE OR REPLACE TABLE` and `SAFE_CAST`, plus schema/dashboard mismatches. | The canonical integration path uses PostgreSQL. Remaining standalone legacy SQL must be treated as reference-only until converted and validated; do not assume every team SQL file is PostgreSQL. |
| Team 05 | PostgreSQL DDL and CSVs, but a missing clean layer and `assigment_marks` typo. | The integrated clean/model path supplies the corrected transformation contract; historical source notes are not the current runbook. |
| Team 07 | PostgreSQL submission had build failures and destructive shared-dimension `DROP`/`CREATE` conflicts. | Shared dimensions belong to Core and must be persistent/upserted. Team 07's legacy script still contains shared-dimension drops and is not safe to run against the shared warehouse until corrected or isolated. |
| Teams 09 and 10 | Legacy BigQuery SQL (`SAFE_CAST`, `SAFE.PARSE_DATE`, `CREATE OR REPLACE TABLE`) and SQLite-compatible rehearsal runners; Team 10 also had duplicate sample CSV copies. | The core PostgreSQL pipeline is canonical. Team 09/10 runners and legacy SQL are local/reference tooling, not proof of Neon execution. Use `origin/team-09` and `origin/team-10`; the extra Team 10 branch is deprecated. |
| Teams 03, 04, 06, 08 | Initial submissions lacked complete, executable layer scripts. | The integrated repository supplies the shared PostgreSQL pipeline and each domain's canonical warehouse objects. |
| Tooling | Multiple local engines and incompatible schema names made validation and integration unclear. | Python handles source discovery, extraction/loading, and ordered orchestration. The active loader uses `psycopg` and PostgreSQL `COPY FROM STDIN`; pandas, SQLAlchemy, or psycopg2 are not assumed unless added to the actual dependency contract. PostgreSQL SQL performs staging DDL, cleaning, modeling, and tests; Power BI owns presentation measures. |

This standardization gives the review team one operational database, one
layer contract, a consistent lineage path, and repeatable validation. It does
not erase the original team submissions; archived material is labeled as such
where it still describes prior tools or results.

## Team ownership and canonical branches

| Team | Topic | Tables / view | Core Integration Owner | Canonical Branch | Legacy / Notes |
|---|---|---|---|---|---|
| Core | Shared architecture, ingestion, conformed dimensions, release gates | `dim_university`, `dim_date`, core pipeline | Core Team C1/C4 roles; names maintained by repository governance | `main` | Do not seed university names or count limits. |
| 01 | Students & Admissions | `dim_student` (shared), `fact_admission` | Core Team C1/C4 roles | `origin/team-01` | Historical SQLite notes are not current instructions. |
| 02 | Academic Programs | `dim_program` (shared), `fact_program_offering` | Core Team C1/C4 roles | `origin/team-02` | Build dashboard measures from the base fact in Power BI. |
| 03 | Faculty Directory | `dim_faculty` (shared), `fact_faculty_year` | Core Team C1/C4 roles | `origin/team-03` | Core owns the conformed faculty dimension contract. |
| 04 | Course Enrolment | `dim_course`, `fact_enrollment` | Core Team C1/C4 roles | `origin/team-04` | References shared dimensions by their contract. |
| 05 | Exams & Grades | `dim_grade`, `fact_exam_result` | Core Team C1/C4 roles | `origin/team-05` | Historical row counts describe sample data only. |
| 06 | Tuition Fees | `dim_fee_type`, `fact_fee_payment` | Core Team C1/C4 roles | `origin/team-06` | Historical row counts describe sample data only. |
| 07 | Scholarships | `dim_scholarship`, `fact_scholarship_award` | Core Team C1/C4 roles | `origin/team-07` | Legacy `03_model/03_model.sql` drops shared tables; do not run on the shared warehouse. |
| 08 | Research & Publications | `dim_journal`, `fact_publication`, `bridge_paper_author` | Core Team C1/C4 roles | `origin/team-08` | Bridge grain and faculty references are validated in the core model. |
| 09 | Campus & Hostels | `dim_facility_type`, `fact_facility_snapshot` | **[Name / GitHub Handle]** — new Core Team member responsible for Team 09 integration | `origin/team-09` | Hostel detail remains in `clean`; use base-table measures in Power BI. |
| 10 | Alumni & Jobs | `dim_employer`, `fact_alumni_placement` | **[Name / GitHub Handle]** — new Core Team member responsible for Team 10 integration | `origin/team-10` | `origin/team-10-alumni-employment` is deprecated and incomplete; do not use as canonical. |

The new Core Team member's exact name/handle is intentionally a placeholder
until supplied. The master assignment applies to Team 09 and Team 10; it does
not imply that individual team members or historical team leads have changed.

## Source lineage and end-to-end flow

### 1. Source and staging

Current prototype CSV/dataset drops are discovered under
`data/universities/<university_code>/` and
`teams/team-*/data/raw/<university_code>/` (the loader also accepts the
repository's underscore team-folder convention). The folder/source metadata
provides the natural university code. Optional `university.csv` metadata
provides the official institution name and location.

`core/integration/02_load_staging.py` discovers source directories and CSVs;
the staging layer retains source fields and records `uni_code`, `source_file`,
`loaded_at`, and file-hash manifest metadata. New and changed files are loaded
as batches. The file hash prevents unchanged files from being reloaded; changed
files replace only that source file's staged rows within the loader's
transaction.

Future university portals, SIS/ERP exports, HEC registry feeds, APIs, and
webhooks should use the same staging contract and include source-system,
batch, and natural-key metadata. Staging is the raw lineage boundary; do not
silently rewrite source values there.

### 2. Clean

`core/integration/03_clean_layer.sql` performs SQL normalization and typing:
trim/case normalization, date and numeric parsing, null handling,
deduplication, and reject/audit recording. Business-key ranking or uniqueness
rules are applied at the clean boundary; invalid/conflicting rows should be
auditable rather than silently discarded.

### 3. Shared dimensions, facts, and bridge

The ordered core pipeline runs shared dimensions before dependent domain
tables. `dim_university` is derived from observed staged `uni_code` values and
optional staged metadata; its natural key is upserted. `dim_date`,
`dim_student`, `dim_program`, and `dim_faculty` are also loaded from source
records under their documented key rules. Domain facts and
`bridge_paper_author` then resolve foreign keys against those dimensions.
Power BI calculates measures from the base facts so new university codes and
periods appear without editing a university allowlist.

**Idempotence and safety caveat:** the ongoing contract is persistent DDL plus
natural-key/grain-key upserts. The shared-dimension script removes former
reporting views using non-cascading `DROP VIEW ... RESTRICT`; it does not drop
warehouse tables.

### 4. Reporting

The primary Power BI model loads the 23 `dw` base tables directly: dimensions,
facts, and `bridge_paper_author`. Build its relationships, slicers, and DAX on
those tables. The six former `dw.v_*` reporting views are no longer created
by the pipeline; `00_remove_dw_reporting_views.sql` removes existing objects.
Direct Neon execution is pending network access. Hostel detail remains in
`clean.hostel_occupancy`; no dedicated `dw` hostel fact table exists. See
[POWERBI_COMPLETE_KPIS_VERIFIED.md](POWERBI_COMPLETE_KPIS_VERIFIED.md) for the
import checklist, view treatment, date roles, and bridge guidance. Do not use a
local HTML snapshot or SQLite rehearsal output as a live Neon report.

## Release blockers and remediation status

| Issue | Status in checked committed snapshot | Required release action |
|---|---|---|
| Core shared-dimension `DROP TABLE` statements in the previously committed snapshot. | **Removed in this pending integration change; not yet Neon-verified.** | Review and merge this persistent DDL/upsert change, then run the pipeline twice against a safe Neon test database and verify stable keys and preserved rows. |
| Team 01 standalone `03_dim_student.sql` and Team 07 legacy `03_model/03_model.sql` contain shared-dimension drops. | **Open isolation/safety issue.** Team 07 drops `dim_student`, `dim_university`, and `dim_date`; Team 01 drops `dim_student`. | Remove those drops or explicitly exclude these legacy scripts from the shared production run order. Team scripts must not rebuild Core-owned dimensions. |
| BigQuery and SQLite legacy team scripts/runners. | **Not uniformly converted.** Teams 02, 09, and 10 still have legacy BigQuery syntax; Team 09/10 runners adapt SQL locally for rehearsal. | Mark as reference-only unless converted to PostgreSQL and tested against Neon. The core SQL pipeline remains the production candidate. |
| Team 10 branch naming. | `origin/team-10` is canonical; `origin/team-10-alumni-employment` is an outdated/incomplete extra branch. | Use `origin/team-10` for review. Deprecate the extra branch in repository governance. |
| Legacy `dw.v_*` presentation views. | View creation is removed from active SQL; the Neon cleanup migration is prepared but direct execution is pending network access. | Run `core/integration/00_remove_dw_reporting_views.sql` against Neon. Use the 23 base tables for Power BI. |

The code change for the core shared-dimension path is included in the pending
integration push, but no Neon-backed end-to-end run has been performed. Team 01
and Team 07 legacy drops remain outside the safe production run order.

## Setup and run

1. Use the repository's supported Python environment and install dependencies
   from its existing dependency files.
2. Copy `.env.example` to `.env` and set `DATABASE_URL` to the Neon PostgreSQL
   connection string. Keep `.env` private and untracked; never paste credentials
   into documentation, issues, or logs.
3. Ensure the source folders are present and that the configured database
   account can create/update the `staging`, `clean`, and `dw` objects.
4. From the repository root, run:

   ```bash
   .venv/bin/python core/integration/run_pipeline.py
   ```

5. **Until the shared-dimension drop blocker is resolved and validated, do not
   run the committed destructive shared-dimension script against a database
   with data you need to preserve.** Review the actual checked-out SQL and
   deployment target first.

## Power BI connection summary

In Power BI Desktop, choose **Get Data → PostgreSQL database**. Use the Neon
endpoint, port, database name, user, and password from approved Neon connection
details (or the non-secret parts of `DATABASE_URL`) and require SSL. Select
schema `dw` and load its 23 base tables (`dim_*`, `fact_*`, and
`bridge_paper_author`) for the primary model. The six former `dw.v_*` views
are no longer created by the pipeline. Run
`core/integration/00_remove_dw_reporting_views.sql` once in Neon to remove any
existing objects; direct execution is pending network access. Follow the
[base-tables-first Power BI guide](POWERBI_COMPLETE_KPIS_VERIFIED.md) for
relationships, date roles, and measure patterns. Configure Power BI Service
refresh and any required gateway/network settings through the approved
deployment process. Do not embed database credentials in a PBIX shared with
reviewers.

## Verification queries

Run the automated checks in `core/integration/06_validation_tests.sql` and
require every returned status to be `PASS`. The following ad-hoc queries
provide additional dynamic checks without fixed university totals:

```sql
-- University dimension members currently present
SELECT uni_code, university_name
FROM dw.dim_university
ORDER BY uni_code;

-- Active object inventory in the warehouse schema
SELECT table_type, count(*) AS object_count
FROM information_schema.tables
WHERE table_schema = 'dw'
GROUP BY table_type
ORDER BY table_type;

-- Confirm the shared university dimension has no duplicate natural keys
SELECT uni_code, count(*) AS copies
FROM dw.dim_university
GROUP BY uni_code
HAVING count(*) > 1;
```

The last query should return no rows. The inventory query is informational;
the live row count is determined by the current batch, not a hardcoded release
threshold.

## Documentation map

- [Core integration runbook](core/integration/README.md)
- [Live ingestion detail](docs/LIVE_INGESTION.md)
- [Hardcode audit and historical findings](docs/HARDCODE_AUDIT.md)
- [Core Team governance](docs/CORE_TEAM_PLAYBOOK.md)
- [Team assignments](docs/INSTRUCTIONS.md)
- [Release snapshot report](docs/RELEASE_INTEGRATION_REPORT.md)
