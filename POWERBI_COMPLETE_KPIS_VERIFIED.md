# HEC University Connect — Power BI Base-Tables-First Guide

## Base-Tables-First Import Checklist

- [ ] Connect Power BI Desktop to the approved Neon PostgreSQL endpoint using SSL.
- [ ] Select schema `dw` and load the 23 base tables listed below: `dim_*`,
      `fact_*`, and `bridge_paper_author`.
- [ ] Do **not** load any `v_*` view into the primary model.
- [ ] Create only one-to-many, single-direction relationships from dimensions
      to facts (and the explicit publication-author bridge relationships below).
- [ ] Keep date roles explicit; use `USERELATIONSHIP` for inactive date roles.
- [ ] Use source-grain year fields such as `academic_year`, `snapshot_year`, and
      `graduation_year` as-is; do not join them to every row of `dim_date`.
- [ ] Validate measures against the table grain and preserve university and
      reporting-period slicers.

## Connection and Primary Table Inventory

In Power BI Desktop choose **Get Data → PostgreSQL database**. Use the
organization-approved Neon host, database, port, username, and password, enable
SSL, then select schema `dw`. Keep credentials out of PBIX files and source
control. The table inventory below is verified against the core warehouse DDL
in [05_dw_model.sql](core/integration/05_dw_model.sql) and
[04_shared_dimensions.sql](core/dimensions/04_shared_dimensions.sql).

| Domain | Base tables to load |
|---|---|
| Shared | `dim_university`, `dim_date` |
| 01 — Admissions | `dim_student`, `fact_admission` |
| 02 — Programs | `dim_program`, `fact_program_offering` |
| 03 — Faculty | `dim_faculty`, `fact_faculty_year` |
| 04 — Enrolment | `dim_course`, `fact_enrollment` |
| 05 — Exams | `dim_grade`, `fact_exam_result` |
| 06 — Fees | `dim_fee_type`, `fact_fee_payment` |
| 07 — Scholarships | `dim_scholarship`, `fact_scholarship_award` |
| 08 — Research | `dim_journal`, `fact_publication`, `bridge_paper_author` |
| 09 — Facilities | `dim_facility_type`, `fact_facility_snapshot` |
| 10 — Alumni | `dim_employer`, `fact_alumni_placement` |

This is 12 dimensions, 10 facts, and one bridge. Hostel occupancy has no
dedicated `dw` base fact table in the current 23-table contract.

## Removed Warehouse Views

These six former views are not part of the target `dw` model, and the pipeline
no longer creates them. The cleanup migration is prepared but direct execution
against Neon is pending network access. Their logic is replaced by Power BI
measures on base tables, avoiding pre-aggregated grains that could duplicate
totals or confuse slicers.

| Former view | Current status / base-table replacement |
|---|---|
| `dw.v_program_dashboard` | Removed; use `fact_program_offering` with `dim_program` and `dim_university` |
| `dw.v_fee_collection_summary` | Removed; use `fact_fee_payment`, `dim_fee_type`, and role-playing dates |
| `dw.v_facility_ratios` | Removed; calculate ratios from `fact_facility_snapshot` and `dim_facility_type` |
| `dw.v_alumni_employment_summary` | Removed; use `fact_alumni_placement` with `dim_student` and `dim_employer` |
| `dw.v_university_executive_summary` | Removed; create separate Power BI measures from each domain fact |
| `dw.v_hostel_occupancy` | Removed; hostel detail remains in `clean.hostel_occupancy` and is not part of the primary `dw` model |

The pipeline runs `core/integration/00_remove_dw_reporting_views.sql` with
`RESTRICT` to avoid silently cascading into other database objects. The script
can also be run directly in Neon; the definitions are absent from the active
warehouse model SQL.

## Relationship and Grain Checklist

- Connect each applicable dimension key to its fact foreign key as **1-to-many,
  single direction**. Do not create dimension-to-dimension relationships.
- Use `dim_university[university_key]` for university slicing. Several facts
  carry `university_key` directly; do not route university filters through
  `dim_student`.
- Connect `dim_student[student_key]` to the student-key columns in enrollment,
  exam, fee, scholarship, and alumni facts.
- Connect `dim_program[program_key]` to `fact_admission`,
  `fact_program_offering`, `fact_enrollment`, and `fact_exam_result`; connect
  `dim_course` to enrollment and exam facts.
- Connect `dim_faculty[faculty_key]` to `fact_faculty_year` and
  `fact_enrollment`. For publications, connect `fact_publication` to
  `bridge_paper_author` on `publication_key`, and `dim_faculty` to the bridge
  on `faculty_key`; keep both relationships single-direction.
- Connect the remaining domain dimensions to matching fact keys:
  `dim_grade` → `fact_exam_result`, `dim_fee_type` → `fact_fee_payment`,
  `dim_scholarship` → `fact_scholarship_award`, `dim_journal` →
  `fact_publication`, `dim_facility_type` → `fact_facility_snapshot`, and
  `dim_employer` → `fact_alumni_placement`.
- Use `dim_date[date_key]` for fact date keys. For
  `fact_fee_payment[due_date_key]` and
  `fact_fee_payment[payment_date_key]`, make due date active and payment date
  inactive; activate payment date in measures with `USERELATIONSHIP`.
- Other fact date keys include `fact_admission[admission_date_key]` and
  `fact_admission[dob_date_key]`, `fact_enrollment[enroll_date_key]`,
  `fact_exam_result[exam_date_key]`, `fact_scholarship_award[award_date_key]`,
  `fact_publication[publication_date_key]`, and
  `fact_alumni_placement[job_start_date_key]`. Choose one active date role per
  fact and activate alternate roles explicitly.
- `academic_year`, `snapshot_year`, `graduation_year`, and `semester_code`
  describe different grains. Do not imply that cross-domain comparisons share
  a common period grain without an explicit business rule.

## Base-Table Measure Patterns

Use fact tables for additive event measures and dimension attributes for
labels/slicers. For example:

```DAX
Applicants =
COUNTROWS ( 'fact_admission' )

Admitted Applicants =
CALCULATE (
    COUNTROWS ( 'fact_admission' ),
    'fact_admission'[is_admitted] = TRUE ()
)

Admission Rate % =
DIVIDE ( [Admitted Applicants], [Applicants] )

Seat Fill % =
DIVIDE (
    SUM ( 'fact_program_offering'[enrolled_count] ),
    SUM ( 'fact_program_offering'[seats] )
)

Faculty Headcount =
DISTINCTCOUNT ( 'dim_faculty'[faculty_key] )

Average Attendance % =
DIVIDE (
    AVERAGE ( 'fact_enrollment'[attendance_percent] ),
    100
)

Exam Pass Rate % =
DIVIDE (
    SUM ( 'fact_exam_result'[pass_flag] ),
    COUNTROWS ( 'fact_exam_result' )
)

Fee Collection Rate % =
DIVIDE (
    SUM ( 'fact_fee_payment'[amount_paid_pkr] ),
    SUM ( 'fact_fee_payment'[amount_due_pkr] )
)

Fee Collection by Payment Date =
CALCULATE (
    SUM ( 'fact_fee_payment'[amount_paid_pkr] ),
    USERELATIONSHIP (
        'dim_date'[date_key],
        'fact_fee_payment'[payment_date_key]
    )
)

Approved Scholarships (PKR) =
CALCULATE (
    SUM ( 'fact_scholarship_award'[amount_awarded_pkr] ),
    'fact_scholarship_award'[award_status] = "Approved"
)

Citations =
SUM ( 'fact_publication'[citations_count] )

Citations for Selected Authors =
CALCULATE (
    SUM ( 'fact_publication'[citations_count] ),
    TREATAS (
        VALUES ( 'bridge_paper_author'[publication_key] ),
        'fact_publication'[publication_key]
    )
)

Facility Utilization % =
DIVIDE (
    SUM ( 'fact_facility_snapshot'[occupied] ),
    SUM ( 'fact_facility_snapshot'[capacity] )
)

Alumni Employment Rate % (Graduation Cohort) =
DIVIDE (
    CALCULATE (
        COUNTROWS ( 'fact_alumni_placement' ),
        'fact_alumni_placement'[is_employed] = TRUE (),
        REMOVEFILTERS ( 'dim_date' )
    ),
    CALCULATE (
        COUNTROWS ( 'fact_alumni_placement' ),
        REMOVEFILTERS ( 'dim_date' )
    )
)
```

`VALUES` returns a distinct set of publication keys, so a paper's citations
are counted once even when multiple selected authors co-authored it. Keep
ordinary publication totals based directly on `fact_publication`.

`dim_date` includes the unknown key `19000101`. Unemployed alumni can carry
that sentinel in `fact_alumni_placement[job_start_date_key]`; a job-start date
slicer can therefore exclude them. The cohort employment-rate measure removes
the job-date filter from numerator and denominator; use the fact's
`graduation_year` for cohort slicing.

Format ratio measures as percentages in Power BI. `Facility Utilization %` is
capacity-weighted across selected snapshots; it is not an average of row-level
percentages. The exam pass measure uses the warehouse's `pass_flag` values
(`0` or `1`).

## Reference

The master [INTEGRATION_FLOW.md](INTEGRATION_FLOW.md) describes the warehouse
pipeline, run order, and operational status. The primary Power BI model is
built from the 23 `dw` base tables above; presentation views are not part of
the active warehouse contract.
