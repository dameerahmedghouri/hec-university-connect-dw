# Team 10 | Alumni & Employment

> **Archived original-submission instructions.** The local SQLite and optional
> BigQuery steps below are historical, not the current production workflow.
> Team 10 integration is managed by Core Team member **[Name / GitHub Handle]**
> on canonical branch `origin/team-10`. The extra
> `origin/team-10-alumni-employment` branch is deprecated. Use the root
> [INTEGRATION_FLOW.md](../../../INTEGRATION_FLOW.md) for current instructions.

[Beginner guide](beginner_guide_team10.md) · [Data dictionary and validation](validation.md)

The source is the Team 10 staging folder at commit 742f2145f220c0a3827ecfe201b710cb4421def3. All 15 CSV files remain unchanged. Data covers the 2021–2024 graduation cohorts at KU, MUET, NED, NUST and QAU.

## Open the dashboard

Open dashboard/index.html in Chrome or Edge with the entire folder intact. No server or installation is required. Overview and Employers use the last saved report. ETL demo replays one example. Validation lists checks from the last successful local build.

## Rebuild

From the repository or extracted archive root with Python 3.10+ and no external packages, run

```powershell
python teams/team-10/run.py
python teams/team-10/04_tests/test_alumni.py
```

The runner reads 01_staging, executes the SQL through a small SQLite compatibility layer, checks the results and rewrites dashboard/report.js only after success. Refresh the browser. If a check fails, the old report remains. Review the exception and source before presenting. Counts, year options, the example ID and test baselines are specific to this dataset.

## Optional BigQuery handoff

Generate a new script with embedded source values using the following command. Use a fresh output filename.

```powershell
python teams/team-10/run.py --bigquery Team10.sql
```

In an approved GoogleSQL project supporting INSERT, run the full script. It creates datasets if permitted and replaces named objects in t10_stg and t10_dev. The raw DDL by itself loads no rows. Review all assertions before using dashboard/05_kpis.sql. Do not commit the generated full script. Native BigQuery execution is pending. The included HTML dashboard reads the local snapshot. This is a historical submission note: the former `dw.v_alumni_employment_summary` view has been removed. The current primary Power BI model uses the 23 `dw` base tables; follow the repository-root [Power BI base-tables-first guide](../../../POWERBI_COMPLETE_KPIS_VERIFIED.md).
