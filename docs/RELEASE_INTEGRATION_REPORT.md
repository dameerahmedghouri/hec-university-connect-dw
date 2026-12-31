# HEC University Connect — Integration Audit & Release Report

> Historical sample-run snapshot only, not a current deployment attestation.
> The reported university IDs and row
> counts describe the source files used for that run; they are not schema
> limits, seed requirements, or current recurring-run expectations. University
> coverage is now derived from staging metadata. See
> [LIVE_INGESTION.md](LIVE_INGESTION.md).
> Current architecture, branch mapping, and release blockers are documented in
> [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md).

**Target Engine:** Neon PostgreSQL 18.7 (`neondb`)  
**Architecture:** 3-Layer Medallion / ROLAP (`staging` → `clean` → `dw`)  
**Historical status:** The recorded sample run reported **36/36 automated
validation tests PASSED**, **0 orphan FKs**, and **0 reconciliation
mismatches**. This is not a statement that the current committed `main` or
current Neon deployment has been revalidated. Shared-dimension destructive
DDL is an open release blocker.

---

## 1. Historical Neon Sample Inventory (Before Reporting-View Removal)

The recorded counts below are a dated snapshot that included six reporting
views. The latest direct Neon catalog check found those six views; removing
them is pending network access. The target `dw` schema contains the 23 base
tables only.

| Schema | Base Tables | Views | Purpose |
| :--- | ---: | ---: | :--- |
| `staging` | 24 | 0 | Raw ELT landing zone (all columns `TEXT` + `uni_code`, `source_file`, `loaded_at`); **43,489 rows** loaded from 120 CSVs |
| `clean` | 26 | 0 | 24 typed/standardized/deduplicated tables + `etl_audit_log` + `etl_rejected_records` |
| `dw` | **23** | **6 (historical)** | **12 dimensions + 10 fact tables + 1 bridge table** |

### `dw` Base Tables (23 Tables)

| Owner | Dimensions (12) | Fact Tables (10) | Bridge (1) |
| :--- | :--- | :--- | :--- |
| **Core** | `dim_university` (5), `dim_date` (9,132) | — | — |
| **Team 01** | `dim_student` (2,000) | `fact_admission` (2,600) | — |
| **Team 02** | `dim_program` (8) | `fact_program_offering` (150) | — |
| **Team 03** | `dim_faculty` (150) | `fact_faculty_year` (450) | — |
| **Team 04** | `dim_course` (11) | `fact_enrollment` (10,000) | — |
| **Team 05** | `dim_grade` (10) | `fact_exam_result` (9,444) | — |
| **Team 06** | `dim_fee_type` (6) | `fact_fee_payment` (6,000) | — |
| **Team 07** | `dim_scholarship` (8) | `fact_scholarship_award` (750) | — |
| **Team 08** | `dim_journal` (10) | `fact_publication` (800) | `bridge_paper_author` (1,631) |
| **Team 09** | `dim_facility_type` (8) | `fact_facility_snapshot` (160) | — |
| **Team 10** | `dim_employer` (11) | `fact_alumni_placement` (1,200) | — |
| **HEC Scorecard** | — | — | — |

---

## 2. Historical Team Branch Consolidation and Current Canonical Refs

All student `*-patch-*` branches were consolidated cleanly into their respective canonical team branches; duplicate commits and the destructive `dameerahmedghouri-patch-1` deletion branch were skipped.

| Branch | Consolidated Sources | Notes |
| :--- | :--- | :--- |
| `team-01` | `origin/team-01` (9 commits) | Preserved; skipped destructive `dameerahmedghouri-patch-1` (deleted `01_staging/`). |
| `team-02` | `origin/team-02` | Includes updated `dashboard/dashboard.png`. |
| `team-03` | `rabiamughal2005-patch-1..4` | Consolidated `01_staging/`, `02_clean/`, `03_model/`, `04_tests/` SQL files. |
| `team-04` | `SakshiMotwani-patch-1..4` | Consolidated `01_staging/`, `02_clean/`, `03_model/`, `04_tests/` SQL files. |
| `team-05` | `origin/team-05` | Already merged into `main`. |
| `team-06` | `hassanahmedghouri12-dotcom-patch-1..4` | Consolidated `01_staging/`, `02_clean/`, `03_model/`, `04_tests/` SQL files. |
| `team-07` | `origin/team-07` | Already merged into `main`. |
| `team-08` | `alishbatahseen-patch-1,2,3,5` + `iqramalik11-patch-1` | Skipped exact duplicates (`alishbatahseen-patch-4`, `iqramalik11-patch-2`); placed publication scripts cleanly under subfolders as `pub_*.py`. |
| `team-09` | `origin/team-09` | Current canonical branch for the campus domain. |
| `team-10` | `origin/team-10` | Current canonical branch for the alumni domain; integrated warehouse, validation, dashboard, and guide. |

`origin/team-10-alumni-employment` is an outdated/incomplete extra branch and
is deprecated. Team 09 and Team 10 integration is managed by Core Team member
**[Name / GitHub Handle]**. Their ownership does not change the documented
domain contribution history.

The base-table contract remains 23 tables (12 dimensions, 10 facts, one
bridge). All row totals in this report are snapshots from the source batch
used at the time and must not be used as ongoing row-count assertions.

---

## 3. Data Quality & Reconciliation Highlights

- **Exact & business-key duplicates quarantined in `clean.etl_rejected_records` (616 rows):**
  - `stg_applicants`: 25 duplicate `applicant_id` rows
  - `stg_admission_status`: 25 duplicate `applicant_id` rows
  - `stg_programs`: 5 `BS-CS` alias rows (duplicates `BSCS` with zero offerings)
  - `stg_faculty`: 5 duplicate `faculty_id` rows
  - `stg_exam_marks`: 556 duplicate `(student_id, course_code, semester_code)` attempts (latest `exam_date` retained → **9,444** clean rows)
- **DQ flags preserved (never silently dropped):**
  - `clean.faculty`: **15** unique rows (20 raw) with blank designation set to `'Unknown'` (`missing_designation_flag`)
  - `clean.enrollments`: **30** rows with `attendance_percent > 100` capped to `100` (`attendance_capped_flag`)
  - `clean.exam_marks`: **318** clean rows flagged (`midterm > 30` capped and/or blank final marked `final_absent_flag`)
  - `clean.publications`: **40** rows with missing `impact_factor` (`missing_impact_factor_flag`)
  - `dw.fact_scholarship_award`: **213** awards exceeding `max_amount_pkr` (`exceeds_program_max`)
- **Unlinked source keys handled cleanly:** `applicants.csv` uses `APP-UNI-NNNNN` (2,600 unique; 2,000 admitted) while student fact tables use `UNI-YY-NNNNN` (2,000 unique) with no cross-walk column. Applicant demographics live directly on `dw.fact_admission` and `dw.dim_student` holds the 2,000 operational students — **exact 23-table spec, zero fabricated mappings, zero orphan FKs**.

---

## 4. Historical Executive Scorecard Snapshot

This is a historical sample previously produced by
`dw.v_university_executive_summary`. It is not loaded or used in Power BI;
current executive KPIs are built from the base facts. This snapshot is not
live data. SQL view definitions and any cleanup are separate from the Power BI
model and require their own approved change.

| Uni | Applicants | Admitted | Students | Faculty | Publications | Fee Collection % | Exam Pass % | Alumni Employed % |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `KU` | 520 | 400 | 400 | 30 | 160 | 83.47% | 97.19% | 80.83% |
| `MUET` | 520 | 400 | 400 | 30 | 160 | 87.34% | 97.51% | 80.42% |
| `NED` | 520 | 400 | 400 | 30 | 160 | 84.07% | 96.93% | 82.50% |
| `NUST` | 520 | 400 | 400 | 30 | 160 | 85.60% | 97.07% | 77.50% |
| `QAU` | 520 | 400 | 400 | 30 | 160 | 85.48% | 97.48% | 81.67% |

---

## 5. Reproducibility

```bash
cp .env.example .env   # set DATABASE_URL
.venv/bin/python core/integration/run_pipeline.py
```

> **Security reminder:** Rotate the Neon `neondb_owner` password if it was ever shared in chat/logs and keep `.env` strictly local (gitignored).
