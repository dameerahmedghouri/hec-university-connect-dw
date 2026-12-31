# Team 09 | Campus & Hostels

> **Archived original-submission instructions.** The SQLite adaptation and
> BigQuery deployment steps below are not the current production workflow.
> Use the root [INTEGRATION_FLOW.md](../../../INTEGRATION_FLOW.md) for Neon
> PostgreSQL setup, current branch ownership, and release status. Team 09
> integration is managed by Core Team member **[Name / GitHub Handle]**.

Historical sample submission. Its listed source coverage is not a runtime limit.

## Run on Windows

Open the repository root in VS Code. In the terminal run these commands with Python 3.10+.

```powershell
python teams/team-09/run.py
python teams/team-09/04_tests/test_pipeline.py
python teams/team-09/run.py --bigquery Team09.sql
```

The first command discovers available files under the configured raw-data roots,
runs SQL in memory and prints hostel results in this order — university, year,
rooms, beds, residents, vacant beds and occupancy. No pip installs are required.
The second tests invalid records and sample ratios. The third writes a new
standalone script with all CSV values embedded. Use a fresh filename on subsequent runs.

## Run in BigQuery

1. Select your team's Google Cloud project and open a GoogleSQL query. Use the same location for both datasets. If you lack dataset creation permission, ask the admin to create t09_stg and t09_dev and omit the first two statements.
2. Paste the entire generated script and run it once. It replaces the named Team 09 tables and views. Do not run the staging definition by itself because the generator adds the raw inserts.
3. Check the job for failed assertions before using the views. A failure stops later statements and does not roll back earlier DDL. Inspect staging, resolve the reported issue and rerun the full build.
4. Run dashboard/05_kpis.sql for the demo datasets. See docs/validation.md for expected results.

Commit only the Team 09 source folder. Keep generated scripts, exports and the original CSVs out of the change.

## Present the offline dashboard

Open dashboard/index.html directly in Chrome or Edge. Keep the dashboard folder together. No server, account, Python or internet is required for viewing.

1. Choose Present, then Pipeline demo. Follow the KU computer lab snapshot FS-KU-0001 from source to testing.
2. Play advances every seven seconds. Pause or use Next and Back to explain each step. The arrow keys also work. Select a stage to jump to it.
3. Open any detailed stage to inspect rows, SQL and modeled tables. Use ETL walkthrough to return.
4. In Testing, try Duplicate snapshot. Restore data before presenting the university comparison.
5. Return to Hostel overview and change the reporting year. In Campus facilities select a facility type for a like-for-like comparison.

The animation illustrates saved results. It does not run cloud jobs. To refresh the snapshot after approved source changes run the following from the repository root.

    python teams/team-09/dashboard/build.py

This runs the warehouse validations and rebuilds dashboard/warehouse.js. Keep that generated snapshot with the HTML so the dashboard works immediately after cloning.
