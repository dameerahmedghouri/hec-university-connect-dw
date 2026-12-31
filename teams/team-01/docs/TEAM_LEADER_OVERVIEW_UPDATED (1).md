# HEC Data Warehouse — Team 01: Students & Admissions

> For the current Neon architecture, central pipeline, and release status, see
> the [integration runbook](../../../INTEGRATION_FLOW.md). Team-local task
> roles do not replace Core ownership of shared dimensions.

## Project Overview
Team 01 is working on the Students & Admissions domain of the HEC Data Warehouse project. The workflow organizes applicant and admission-related source data so it can be prepared, modelled, validated, and used for analysis.

## Source Files
- `applicants.csv`
- `admission_status.csv`

Confirm exact columns, data types, key definitions, and relationships against the repository's Data Dictionary and Shared Keys documentation.

## End-to-End Workflow
1. **Source loading and staging** — load raw CSV data into staging tables and verify record counts.
2. **Data cleaning and quality checks** — review text casing, date formats, missing values, duplicates, and invalid values where applicable.
3. **Dimensional modelling** — build `dim_student` and `fact_admission` according to approved project requirements.
4. **Testing and validation** — run SQL checks for keys, relationships, data quality, and expected results.
5. **Analytics and dashboard** — present insights using validated queries and confirmed metrics.

## Team Workstreams

| Workstream | Main responsibility | Evidence to check |
|---|---|---|
| Staging and source loading | Load raw CSV files and verify record counts | Loading/setup SQL and row-count results |
| Data cleaning | Prepare consistent, analysis-ready data and review quality issues | Cleaning SQL and before/after quality report |
| Modelling and validation | Build `dim_student` and `fact_admission`, then validate outputs | Modelling SQL, integrity-test results, analytical queries |
| Coordination and integration | Coordinate task dependencies, review deliverables, and keep documentation consistent | Task/status overview, review notes, integration checklist |

## Dashboard Planning
These are proposed views; include them only if the schema and project requirements support them:
- Applicant and admission-status summary
- University-wise comparison
- Admission-decision breakdown
- Merit-number analysis, if available and appropriate
- Filters by university and admission status, where supported

All dashboard figures should come from validated SQL queries. Define each metric clearly and verify its result before presenting it.

## Integration and Quality Checklist
- [ ] Confirm source columns and data types using the Data Dictionary.
- [ ] Confirm keys and relationships using the Shared Keys documentation.
- [ ] Compare staging row counts with source-file counts.
- [ ] Review the cleaning rules and before/after quality report.
- [ ] Confirm that `dim_student` and `fact_admission` follow the approved modelling rules.
- [ ] Review integrity-test results and resolve any failures.
- [ ] Check that dashboard metrics match validated query outputs.
- [ ] Ensure the README, member reports, SQL scripts, and dashboard documentation agree.

## Project Status
Update statuses only after checking actual deliverables in the repository.

- **Staging and source loading:** Reported complete by the team; verify loading scripts and row-count evidence.
- **Data cleaning:** Reported complete by the team; verify cleaning scripts and quality report.
- **Modelling and testing:** Confirm completion against modelling SQL and test results.
- **Dashboard:** Confirm the selected technology and implementation status before marking complete.

## Documentation Note
This file provides a team-level overview and a checklist for reviewing integration. Use the repository documentation and actual project outputs as the source of truth for schema details, keys, metrics, and completion status.
