# HEC University Connect — Integration Audit & Release Report

**Target Engine:** Neon PostgreSQL 18.7 (`neondb`)  
**Architecture:** 3-Layer Medallion / ROLAP (`staging` → `clean` → `dw`)  
**Live Status:** Deployed & Verified — **32/32 automated validation tests PASSED**, **0 orphan FKs**, **0 reconciliation mismatches**

---

## 1. Live Neon Warehouse Inventory

| Schema | Base Tables | Views | Purpose |
| :--- | ---: | ---: | :--- |
| `staging` | 24 | 0 | Raw ELT landing zone (all columns `TEXT` + `uni_code`, `source_file`, `loaded_at`); **43,489 rows** loaded from 120 CSVs |
| `clean` | 26 | 0 | 24 typed/standardized/deduplicated tables + `etl_audit_log` + `etl_rejected_records` |
| `dw` | 26 | 5 | 6 conformed shared dims, 8 domain dims, 11 fact tables, 1 bridge table, 5 analytical views |

**Analytical Views in `dw`:**
- `dw.v_university_executive_summary` (5 rows — HEC cross-domain scorecard)
- `dw.v_program_dashboard` (150 rows — Team 02 deliverable)
- `dw.v_fee_collection_summary` (Team 06 billed vs. collected vs. collection rate)
- `dw.v_facility_ratios` (160 rows — Team 09 deliverable)
- `dw.v_alumni_employment_summary` (Team 10 employment rate, salary, time-to-job)

---

## 2. Team-by-Team Audit (`team-01` → `team-10`)

| Team | Domain | Branch Status vs `main` | Repo Folder Findings & Issues | Integrated `dw` Tables (Rows) |
| :--- | :--- | :--- | :--- | :--- |
| **Team 01** | Students & Admissions | **1 unmerged commit** (`1247768`, byte-identical copy of `member2_cleaning (1).sql` — do **not** merge raw SQL) | SQLite syntax (`date()`), broken ref `clean_applicants_v4`, duplicate `(1)` filenames, no `03_model/` or `04_tests/`. Local `.db` files on disk are gitignored (`e948f21`). | `dim_applicant` (2,600), `dim_student` (2,000), `fact_admission` (2,600) |
| **Team 02** | Academic Programs | Merged (0 ahead) | BigQuery syntax (`CREATE OR REPLACE TABLE`, `INT64`), conflicts on `dim_program`. Good business rule: exclude alias `BS-CS`. | `dim_program` (8), `fact_program_offering` (150), `v_program_dashboard` (150) |
| **Team 03** | Faculty Directory | Merged (0 ahead) | Empty workspace (`.gitkeep` only) | `dim_faculty` (150), `fact_faculty_year` (450) |
| **Team 04** | Course Enrolment | Merged (0 ahead) | Empty workspace (`.gitkeep` only) | `dim_course` (11), `fact_enrollment` (10,000) |
| **Team 05** | Exams & Grades | Merged (0 ahead) | Typo `assigment_marks` in staging; missing `02_clean/` SQL (CSV outputs committed directly); expected 9,444 unique results. | `dim_grade` (10), `fact_exam_result` (9,444) |
| **Team 06** | Tuition Fees | Merged (0 ahead) | Empty workspace (`.gitkeep` only) | `dim_fee_type` (6), `fact_fee_payment` (6,000), `v_fee_collection_summary` |
| **Team 07** | Scholarships | Merged (0 ahead) | Strong PostgreSQL design & reconciliation tests, but `DROP/CREATE CASCADE` conflicts on shared dims (`dim_student`, `dim_university`, `dim_date`); mixed `dw.etl_rejected_records` vs `clean.etl_rejected_records`. | `dim_scholarship_program` (8), `dim_award_status` (3), `fact_scholarship_award` (750) |
| **Team 08** | Research & Publications | Merged (0 ahead) | Empty workspace (`.gitkeep` only) | `dim_journal` (10), `fact_publication` (800), `bridge_paper_author` (1,631) |
| **Team 09** | Campus & Hostels | Merged (0 ahead) | Docs/planning markdowns only; no SQL yet. Requested `v_facility_ratios`. | `dim_facility_type` (8), `fact_facility_snapshot` (160), `fact_hostel_occupancy` (60), `v_facility_ratios` (160) |
| **Team 10** | Alumni & Employment | Merged (0 ahead) | Duplicate raw CSV copies placed inside `01_staging/<UNI>/` (already present in `data/universities/`); no `02_clean/`, `03_model/`, or `04_tests/`. | `dim_employer` (11), `fact_alumni_placement` (1,200), `v_alumni_employment_summary` |

> **Shared Dimension Resolution:** All shared dimensions (`dim_university`, `dim_date`, `dim_program`, `dim_faculty`, `dim_student`, `dim_applicant`) are now owned exclusively by [04_shared_dimensions.sql](../core/dimensions/04_shared_dimensions.sql), eliminating every cross-team `DROP/CREATE` conflict.

---

## 3. Data Quality & Reconciliation Highlights

- **Exact & business-key duplicates quarantined in `clean.etl_rejected_records` (616 total rows):**
  - `stg_applicants`: 25 duplicate `applicant_id` rows
  - `stg_admission_status`: 25 duplicate `applicant_id` rows
  - `stg_programs`: 5 `BS-CS` alias rows (duplicates `BSCS` with zero offerings)
  - `stg_faculty`: 5 duplicate `faculty_id` rows
  - `stg_exam_marks`: 556 duplicate `(student_id, course_code, semester_code)` attempts (latest `exam_date` retained → **9,444** clean rows)
- **DQ flags preserved (never silently dropped):**
  - `clean.faculty`: **15** unique rows with blank designation set to `'Unknown'` (`missing_designation_flag`)
  - `clean.enrollments`: **30** rows with `attendance_percent > 100` capped to `100` (`attendance_capped_flag`)
  - `clean.exam_marks`: **318** clean rows flagged (`midterm > 30` capped and/or blank final marked `final_absent_flag`)
  - `clean.publications`: **40** rows with missing `impact_factor` (`missing_impact_factor_flag`)
  - `dw.fact_scholarship_award`: **213** awards exceeding `max_amount_pkr` (`exceeds_program_max`)
- **Unlinked source keys handled cleanly:** `applicants.csv` uses `APP-UNI-NNNNN` (2,600 unique; 2,000 admitted) while student fact tables use `UNI-YY-NNNNN` (2,000 unique) with no cross-walk column. Modeled separately as `dw.dim_applicant` and `dw.dim_student` (zero fabricated mappings, zero orphan FKs).

---

## 4. Executive Scorecard (`dw.v_university_executive_summary`)

| Uni | Applicants | Admitted | Students | Faculty | Publications | Fee Collection % | Exam Pass % | Alumni Employed % |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `KU` | 520 | 400 | 400 | 30 | 160 | 83.47% | 97.19% | 80.83% |
| `MUET` | 520 | 400 | 400 | 30 | 160 | 87.34% | 97.51% | 80.42% |
| `NED` | 520 | 400 | 400 | 30 | 160 | 84.07% | 96.93% | 82.50% |
| `NUST` | 520 | 400 | 400 | 30 | 160 | 85.60% | 97.07% | 77.50% |
| `QAU` | 520 | 400 | 400 | 30 | 160 | 85.48% | 97.48% | 81.67% |

---

## 5. GitHub PR & Release Checklist

1. **Create a release integration PR branch** (do not commit directly to `main`, and verify `.env` and `.venv` remain ignored):
   ```bash
   git checkout -b release/hec-dw-integration
   git add .env.example core/dimensions/ core/integration/ docs/RELEASE_INTEGRATION_REPORT.md
   git status
   git commit -m "feat(dw): integrate all 10 teams into 3-layer Medallion DW on Neon PostgreSQL"
   git push -u origin release/hec-dw-integration
   ```
2. **Open PR** `release/hec-dw-integration` → `main` (note: `gh` CLI is not installed in this environment, so create/merge the PR in the GitHub UI).
3. **Close/archive stale branch commit `origin/team-01` (`1247768`)**: verified byte-identical to `teams/team-01/02_clean/member2_cleaning (1).sql` already on `main`.
4. **Optional repo hygiene PR (follow-up):** remove duplicated raw CSVs from `teams/team-10/01_staging/` and delete the unused `origin/team-10-alumni-employment` branch once approved by the course lead.
5. **Security:** rotate the Neon `neondb_owner` password that was pasted in chat and update local `.env` (never commit `.env`).
6. **Reproducibility:**
   ```bash
   cp .env.example .env   # set DATABASE_URL
   .venv/bin/python core/integration/run_pipeline.py
   ```
