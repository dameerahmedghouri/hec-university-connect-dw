
# HEC University Connect — Data Warehouse

A collaborative academic Data Warehouse project integrating operational data from dynamically discovered universities into a centralized analytical warehouse.

## HEC Review Team: Start Here

The canonical architecture, before/after integration history, team ownership,
branch policy, release blockers, setup, Power BI connection guidance, and SQL
verification queries are in [INTEGRATION_FLOW.md](INTEGRATION_FLOW.md). The
production candidate is a shared Neon PostgreSQL ROLAP pipeline:
`staging` → `clean` → `dw`. The primary Power BI model imports only the 23
`dw` base tables. See the
[Power BI KPI guide](docs/POWERBI_COMPLETE_KPIS_VERIFIED.pdf).

Team 09 (Campus & Hostels) and Team 10 (Alumni & Jobs) are managed and
integrated by the new Core Team member **[Name / GitHub Handle]**. The
canonical branches are `origin/team-09` and `origin/team-10`; the extra
`origin/team-10-alumni-employment` branch is deprecated.
Standalone Team 02/09/10 BigQuery or SQLite submissions are archived
reference-only material and are not called by the Neon PostgreSQL runtime.
The exact Type 1/2/3 dimension mapping and effective-date rules are in
[INTEGRATION_FLOW.md](INTEGRATION_FLOW.md).

> **Deprecated branch:** `team-10-alumni-employment` is an incomplete historical submission. Use canonical `team-10` / `main` for current Neon PostgreSQL and Power BI instructions. The shared `dw` reporting-view cleanup is provided in `core/integration/00_remove_dw_reporting_views.sql`; this legacy branch does not contain the active shared pipeline.

---

## Repository Structure

```text
hec-university-connect-dw/
│
├── data/                          # Raw operational database dumps from universities
│   └── universities/<code>/       # One discovered source folder per university
│
├── core/                          # Shared warehouse standards and reference materials
│   ├── seed/                      # Data dictionary and naming conventions
│   ├── dimensions/                # Conformed shared dimension layer (after integration)
│   └── integration/               # Cross-team merge and integration scripts
│
├── docs/                          # Project-wide guides, reports, and review docs
│   ├── POWERBI_COMPLETE_KPIS_VERIFIED.pdf
│   ├── INSTRUCTIONS.md
│   └── ...
│
├── teams/                         # Individual team workspaces
│   ├── team-01/                   # Students & Admissions
│   ├── team-02/                   # Academic Programs
│   ├── team-03/                   # Faculty Directory
│   ├── team-04/                   # Course Enrolment
│   ├── team-05/                   # Exams & Grades
│   ├── team-06/                   # Tuition Fees
│   ├── team-07/                   # Scholarships
│   ├── team-08/                   # Research & Publications
│   ├── team-09/                   # Campus & Hostels
│   └── team-10/                   # Alumni & Employment
│       ├── 01_staging/            # Raw ingested tables from university data dumps
│       ├── 02_clean/              # SQL cleaning and transformation scripts
│       ├── 03_model/              # Dimension and Fact table DDL & population scripts
│       ├── 04_tests/              # Data quality and integrity validation queries
│       ├── dashboard/             # Looker Studio / Power BI dashboard files
│       └── docs/                  # Team-specific documentation and data dictionary
│
└── README.md
```

---

## Source Data — University Operational Dumps

Source folders under `data/universities/<university_code>/` and
`teams/team-*/data/raw/<university_code>/` are discovered at load time. Each may
contain domain CSV exports from an ERP, LMS, or Student Information System.
Optional `university.csv` metadata provides the institution's official name,
city, and province; the folder code remains the natural key.

**Tables available in each university folder:**

| File | Team Owner | Content |
| :--- | :--- | :--- |
| `applicants.csv` | Team 01 | Student admission applications (dirty: mixed casing, 3 date formats) |
| `admission_status.csv` | Team 01 | Admitted / Rejected / Waiting decisions with merit numbers |
| `programs.csv` | Team 02 | Degree programs (dirty: inconsistent credit hours format) |
| `university_programs.csv` | Team 02 | Year-wise seats, enrolled count, and courses offered per program |
| `faculty.csv` | Team 03 | Faculty profiles (dirty: salary as text with commas, missing designations) |
| `faculty_yearly.csv` | Team 03 | Year-wise salary, courses taught, years of experience |
| `course_sections.csv` | Team 04 | Course sections with assigned faculty and semester |
| `enrollments.csv` | Team 04 | Student-section enrolment with attendance (dirty: %, >100, mixed dates) |
| `exam_marks.csv` | Team 05 | Midterm, final, and assignment marks (dirty: blanks, out-of-range values) |
| `grade_scale.csv` | Team 05 | Grade letter to grade point mapping (A+ to F) |
| `fee_types.csv` | Team 06 | Fee category reference lookup |
| `fee_challans.csv` | Team 06 | Fee vouchers issued to students (dirty: amounts with commas) |
| `bank_payments.csv` | Team 06 | Bank payment records (only ~85% of challans have matching payments) |
| `scholarship_programs.csv` | Team 07 | Available scholarship schemes and funders |
| `scholarship_awards.csv` | Team 07 | Student scholarship award records (dirty: mixed statuses, mixed dates) |
| `journals.csv` | Team 08 | Academic journal reference list with quartile rankings |
| `publications.csv` | Team 08 | Published research papers (dirty: citations with text, missing impact factor) |
| `paper_authors.csv` | Team 08 | Bridge table: paper-to-faculty many-to-many author links |
| `facility_types.csv` | Team 09 | Campus facility type reference list |
| `facilities.csv` | Team 09 | Year-wise facility snapshot: capacity vs occupied |
| `hostel_occupancy.csv` | Team 09 | Hostel-level rooms, capacity and students living count |
| `employers.csv` | Team 10 | Employer reference lookup with industry and size |
| `graduates.csv` | Team 10 | Graduate records with graduation year and final CGPA |
| `employment_survey.csv` | Team 10 | Alumni employment status, salary, and time-to-job (dirty: salary as text) |

---

## Team Workflow

```
data/universities/<code>/ or teams/team-*/data/raw/<code>/
         │
         ▼
Python source discovery and batch load → shared Neon `staging`
         │
         ▼
PostgreSQL SQL → `clean` (normalize, type, deduplicate, audit rejects)
         │
         ▼
PostgreSQL SQL → `dw` (shared dimensions, domain facts, bridge, views)
         │
         ▼
Power BI primary model from `dw` base tables / optional SQL quick-check views
```

The central production run order is documented in
[core/integration/README.md](core/integration/README.md). Historical row counts
and engine-specific team rehearsal examples are not live operational limits;
consult the master flow before running legacy team scripts.

> **Project Documentation & Guides:**
> - [Master Integration Flow & Release Guide](INTEGRATION_FLOW.md)
> - [Team Domain Instructions & Mapping](docs/INSTRUCTIONS.md)
> - [Git & GitHub Beginner's Guide (CLI + VS Code / Desktop App)](docs/GIT_GUIDE.md)
> - [Core Team Operations & Review Playbook](docs/CORE_TEAM_PLAYBOOK.md)
> - [Data Dictionary & Shared Keys](core/seed/DATA_DICTIONARY.md)
