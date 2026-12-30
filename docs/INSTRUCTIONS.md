# HEC University Connect - Project Execution & Team Instructions

Welcome to the **HEC University Connect Data Warehouse** project.

This document serves as the master instructional guide for all student teams (**Team 01 to Team 10**) and the **Core Team** on how to ingest, clean, model, and integrate dynamically discovered university data into a centralized analytical data warehouse.

The **production runbook is [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md)**.
The canonical target is Neon PostgreSQL with shared `staging` → `clean` → `dw`
schemas; local SQLite/DuckDB and legacy BigQuery examples are historical or
rehearsal tooling unless explicitly converted and validated for PostgreSQL.
Team 09 and Team 10 integration is managed by Core Team member
**[Name / GitHub Handle]**.

---

## 1. Source Data Organization

Operational database dumps are placed in one source-code folder per institution:

```text
data/universities/
└── <university_code>/
```

Team raw drops may also use `teams/team-*/data/raw/<university_code>/`.
Loaders discover folders and source files instead of maintaining an institution
allowlist.

Each university folder contains the operational transactional tables exported from that university's enterprise database systems (e.g. `applicants.csv`, `enrollments.csv`, `exam_marks.csv`, `fee_challans.csv`, etc.).

---

## 2. Team Topic Assignment & Source File Mapping

Each team owns one specific business process domain. To begin work, team members must inspect the source tables from each university corresponding to their assigned topic:

| Team | Domain / Topic | Tables to Ingest from Each University (`data/universities/<UNI>/`) | Target Warehouse Tables to Build |
| :--- | :--- | :--- | :--- |
| **Team 01** | Students & Admissions | `applicants.csv`, `admission_status.csv` | `dim_student` *(Shared)*<br>`fact_admission` |
| **Team 02** | Academic Programs | `programs.csv`, `university_programs.csv` | `dim_program` *(Shared)*<br>`fact_program_offering` |
| **Team 03** | Faculty Directory | `faculty.csv`, `faculty_yearly.csv` | `dim_faculty` *(Shared)*<br>`fact_faculty_year` |
| **Team 04** | Course Enrolment | `course_sections.csv`, `enrollments.csv` | `dim_course`<br>`fact_enrollment` |
| **Team 05** | Exams & Grades | `exam_marks.csv`, `grade_scale.csv` | `dim_grade`<br>`fact_exam_result` |
| **Team 06** | Tuition Fees | `fee_types.csv`, `fee_challans.csv`, `bank_payments.csv` | `dim_fee_type`<br>`fact_fee_payment` |
| **Team 07** | Scholarships | `scholarship_programs.csv`, `scholarship_awards.csv` | `dim_scholarship`<br>`fact_scholarship_award` |
| **Team 08** | Research & Publications | `journals.csv`, `publications.csv`, `paper_authors.csv` | `dim_journal`<br>`fact_publication`<br>`bridge_paper_author` |
| **Team 09** | Campus & Hostels | `facility_types.csv`, `facilities.csv`, `hostel_occupancy.csv` | `dim_facility_type`<br>`fact_facility_snapshot`<br>`v_facility_ratios`, `v_hostel_occupancy` |
| **Team 10** | Alumni & Jobs | `employers.csv`, `graduates.csv`, `employment_survey.csv` | `dim_employer`<br>`fact_alumni_placement`<br>`v_alumni_employment_summary` |

---

## 3. Step-by-Step Team Workflow

### Step 1: Ingestion & Staging (`01_staging/`)
1. Navigate to your team workspace under `teams/team-XX/`.
2. Fetch your assigned domain tables from all discovered university source folders.
3. Use the central Python loader to load source batches into the shared
   PostgreSQL `staging` schema without modifying raw values. Team-local
   `tNN_stg` schemas in historical materials are not the integrated contract.
4. Keep the raw data in its native form to preserve the original state for auditability.

### Step 2: Data Profiling & Cleaning (`02_clean/`)
Operational exports contain standard real-world data quality issues that are
normalized in PostgreSQL SQL under the shared `clean` schema:
- **Inconsistent String Formats**: Trimming leading/trailing whitespaces and standardizing mixed casing (e.g., student names, city names, degree labels).
- **Gender Codes**: Standardizing variants (`m`, `f`, `Male`, `Female`, `MALE`) into conformed categories (`Male`, `Female`).
- **Date Formatting**: Parsing mixed date formats (`DD/MM/YYYY`, `YYYY-MM-DD`, `DD-Mon-YYYY`) into standard SQL `DATE` types (`YYYY-MM-DD`).
- **Data Type Casting**: Converting formatted numeric values into PostgreSQL
  `INTEGER`/`BIGINT`/`NUMERIC` types appropriate to the field.
- **Deduplication**: Identifying and removing duplicate transactional submissions.
- **Handling Incomplete Records**: Addressing missing final exam marks (absent students), unpaid fee vouchers (challans without payments), and missing designations.

### Step 3: Dimensional Modeling (`03_model/`)
Using the cleaned data in `clean`, populate domain warehouse objects in `dw`
through the ordered integration SQL:
1. **Dimension Table**: Create your descriptive dimension table (`dim_<entity>`) with proper primary keys. Teams 01, 02, and 03 must also expose their conformed shared dimensions (`dim_student`, `dim_program`, `dim_faculty`).
2. **Fact Table**: Create your event/measurement ledger (`fact_<process>`) containing foreign keys linking to the shared dimensions, along with numeric measures. Document the single-sentence grain of your fact table.

### Step 4: Quality & Integrity Testing (`04_tests/`)
Write validation SQL queries to verify your models:
- Verify primary keys are unique and non-null.
- Verify every foreign key finds a matching record in the dimension table (no orphan keys).
- Verify numeric metrics are within realistic ranges (e.g., marks between 0–100, attendance between 0–100%, amounts ≥ 0).
- Reconcile row counts and financial totals dynamically to the current source
  batch; do not assert fixed university counts or sample row totals in
  recurring-run checks.

### Step 5: Analytics & Dashboards (`dashboard/` & `docs/`)
- Write analytical SQL queries to answer your assigned business questions.
- Connect your modeled tables to Looker Studio or Power BI to build your domain dashboard.
- Document your tables and column definitions in `teams/team-XX/docs/`.

---

## 4. Shared Key Standards

To ensure that fact tables join cleanly across all teams in the final warehouse:
- **University Code (`uni_code`)**: Natural key from the source folder or source metadata.
- **Student Identifier (`student_id`)**: Standardized as `UNI-YY-NNNNN`, using the source institution code.
- **Faculty Identifier (`faculty_id`)**: Standardized as `UNI-F-NNNN`, using the source institution code.
- **Program Identifier (`program_code`)**: Standard codes: `BSCS`, `BSEE`, `BBA`, `BSME`, `BSSE`, `BSCE`.
- **Date Key (`date_key`)**: Standard format `YYYYMMDD` (Unknown member key: `19000101`).

## Team 09 and Team 10 integration ownership

The new Core Team member **[Name / GitHub Handle]** manages and integrates
Team 09 (Campus & Hostels) and Team 10 (Alumni & Jobs). Their canonical
branches are `origin/team-09` and `origin/team-10`. The extra
`origin/team-10-alumni-employment` branch is deprecated. See the master
integration flow for object inventory, current SQL compatibility status, and
release blockers.
