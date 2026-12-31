# University Hardcode Audit

> Historical pre-refactor findings and plan. This report documents the
> repository state before the dynamic-ingestion changes; it is not a statement
> that every listed assumption remains in current code. For current
> architecture, branch mapping, and release blockers, see
> [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md).

## Scope and repository layout

This is the pre-refactor audit of the tracked SQL, Python, tests, and operational
documentation in this checkout. The paths named in the request
(`sql/shared/01_dw_ddl.sql`, `02_clean.sql`, `03_dw.sql`,
`etl/load_staging.py`, and `04_tests.sql`) do not exist here. Their active
counterparts are `core/dimensions/04_shared_dimensions.sql`,
`core/integration/03_clean_layer.sql`,
`core/integration/05_dw_model.sql`,
`core/integration/02_load_staging.py`, and
`core/integration/06_validation_tests.sql`.

## Findings before refactor

### Executable pipeline and tests

| File | Hardcoded assumption |
| --- | --- |
| `core/dimensions/04_shared_dimensions.sql` | Inserts a fixed set of university codes, names, cities, and provinces into `dw.dim_university`; the table is also dropped and rebuilt on each run. |
| `core/integration/06_validation_tests.sql` | C01 requires exactly five `dw.dim_university` rows; V01 requires exactly five executive-summary rows. |
| `core/integration/02_load_staging.py` | `UNIVERSITIES` lists the five source folders; ingestion loops only those entries and truncates all staging tables before each load. |
| `core/integration/01_create_schemas_and_staging.sql` | Drops all staging tables before creating them, preventing a persistent append/recurring landing zone. |
| `teams/team-07/03_model/03_model.sql` | Defines and statically seeds the shared university dimension with a fixed list. |
| `teams/team-04/03_model/integration.sql` | Maps specific university codes to names in a `CASE`; new codes fall through to “Unknown University.” |
| `teams/team-02/04_tests/04_test_program_model.sql` | Uses a `NOT IN` allowlist of university codes. |
| `teams/team-02/01_staging/01_stg_load_raw.py` | Maintains a separate hardcoded list of source university folders. |
| `teams/team-01/01_staging/data_ingestion.py` | Maintains a hardcoded university list for source-file ingestion. |
| `teams/team-01/01_staging/check_tables.py` and `teams/team-01/04_tests/check_tables.py` | Maintain hardcoded university lists for discovery/checking. |
| `teams/team-01/01_staging/team01_new stagingg.sql` and `teams/team-01/02_clean/team01_new cleaningg.sql` | Translate specific university-code misspellings in `CASE` expressions. |
| `teams/team-09/run.py` | Maintains a university tuple and fixed per-file row-count assumptions in its local rehearsal loader. |
| `teams/team-10/run.py` | Maintains a fixed campus list, fixed source row counts, and a university-specific report sample ID. |
| `teams/team-10/02_clean/02_clean_alumni.sql` and `teams/team-10/04_tests/04_tests.sql` | Assert fixed graduate, survey, employer, and fact row totals derived from the prototype source set. |
| `teams/team-10/04_tests/04_test_alumni.sql` | Requires exactly five university groups and assumes a fixed count of four cohorts and a fixed graduate total per group. |
| `teams/team-09/04_tests/test_pipeline.py` and `teams/team-10/04_tests/test_alumni.py` | Use a particular university code in assertions instead of deriving the institution from the test data. |
| `teams/team-09/04_tests/04_test_campus.sql` | Assumes fixed source, fact, and university-period totals instead of source/view reconciliation. |
| `teams/team-01` through `teams/team-10` `01_staging/01_staging.sql` files | Repeat the fixed prototype university path list in source comments. |

Other numeric checks in the team test suites validate domain-specific measures or
snapshot fixture sizes; they are not university-dimension cardinality checks.
They should be versioned as fixture expectations only where the fixture itself
is intentionally fixed.

### Operational documentation

| File | Hardcoded assumption |
| --- | --- |
| `README.md` | Describes the warehouse and raw folder tree as limited to a named, fixed set of universities. |
| `core/integration/README.md` | States a fixed number of universities and CSV files, and labels the pipeline idempotent while its staging loader truncates tables. |
| `core/seed/DATA_DICTIONARY.md` | Describes a fixed participating-university set and instructions to select from that fixed set. |
| `docs/INSTRUCTIONS.md` | Gives a fixed source folder list and says teams fetch from a fixed number of directories. |
| `docs/RELEASE_INTEGRATION_REPORT.md` | Reports fixed university and view row counts as if they were live system expectations. |
| Team 01 notes, Team 02 documentation, Team 09 validation/onboarding docs, and Team 10 validation/tutorial docs | Repeat the fixed source-university count/list or sample-specific expected counts. These are retained only when explicitly labeled as historical examples. |

The raw prototype itself contains real source files and university identifiers.
Those are data, not executable allowlists. They remain valid inputs; ingestion
must discover their folders rather than embed those identifiers in code.

## Dynamic refactor plan

1. Discover each institution from raw source-directory metadata and each
   available CSV; accept both the repository's current
   `data/universities/<university_code>/` convention and team drops under
   `teams/team-*/data/raw/<university_code>/`.
2. Keep the staging schema and raw records persistent. Append a file only when
   its content hash is new; when the same source file changes, replace only that
   file's prior staging rows in the same transaction. Retain `uni_code`,
   `source_file`, `loaded_at`, and a file manifest for lineage and replay.
3. Normalize and deduplicate through the clean layer. University identity is
   the normalized source `uni_code`; optional source metadata supplies the
   official name and location. Unknown labels are not mapped through SQL
   `CASE`/`IN` lists.
4. Populate `dw.dim_university` by selecting distinct observed staging/clean
   natural keys and upserting on `uni_code`. Populate shared dimensions before
   facts; do not make a university addition depend on DDL or a hand-edited seed.
5. Test uniqueness, valid source-to-dimension coverage, orphan keys, and
   source-to-warehouse reconciliation. Do not compare the university count to a
   fixed literal. Reporting views aggregate from warehouse rows and periods.
6. Route future portals, SIS/ERP exports, HEC registries, and APIs/webhooks
   through the same staging contract and preserve source-system/batch metadata.

See [LIVE_INGESTION.md](LIVE_INGESTION.md) for the HEC-facing operation model
and data-flow explanation.
