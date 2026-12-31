# Live and Recurring University Ingestion

> The root [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md) is the current HEC
> review runbook and release-status source of truth. Core shared-dimension SQL
> now uses persistent DDL/upserts in the pending integration change, but a
> Neon-backed recurring-run validation has not yet been completed.

## HEC review summary

- **How many universities can the warehouse support?** There is no
  university-count ceiling in the warehouse schema. The practical bound is
  Neon storage, compute, connection, and service-tier capacity.
- **Where does a new university's data come from?** Today, source CSV/dataset
  drops are discovered in `data/universities/<university_code>/` or
  `teams/team-*/data/raw/<university_code>/`. A source folder's code becomes the
  staging natural key. In production, university portals, SIS/ERP exports, HEC
  registry feeds, and APIs/webhooks can land in the same staging contract.
- **How does recurring ingestion work?** A file manifest and content hash make
  repeated delivery idempotent. New/changed files are batch-loaded to staging
  with source lineage, cleaned and deduplicated, then dimensions are loaded
  before facts. Natural-key upserts avoid creating duplicate university rows.
  Automated checks validate source-to-warehouse coverage, uniqueness,
  referential integrity, and reconciliation without expecting a fixed
  university count.

Team 09 (Campus & Hostels) and Team 10 (Alumni & Jobs) are managed and
integrated by the new Core Team member **[Name / GitHub Handle]**. Their
canonical branches are `origin/team-09` and `origin/team-10`; the extra
`origin/team-10-alumni-employment` branch is deprecated.

The target integrated `dw` inventory is 23 base tables and no presentation
views. The pipeline no longer creates the six former reporting views; direct
Neon cleanup is pending network access. Power BI calculates KPIs from base
tables. Row totals such as the approximate 33,000-row figure are
batch-dependent snapshots, not schema constraints or recurring-run test
expectations.

## Data lineage

```text
CSV / dataset drops                     External source feeds
data/universities/<code>/               University portals
teams/team-*/data/raw/<code>/           SIS / ERP exports
                                       HEC registries, APIs, webhooks
              \                         /
               \                       /
                 staging (raw, append/batch, source metadata)
                                |
                   clean (normalize, type, quarantine,
                          deterministic deduplication)
                                |
                   dw (shared dimensions, then facts/bridges)
                                |
              dynamic views, dashboards, and reporting
```

Staging retains source values as supplied and captures the institution code,
source path, load timestamp, and file-manifest metadata. Cleaning is the
normalization boundary: it trims and standardizes keys, converts types and
nulls, logs rejected rows, and uses deterministic row ranking or business-key
upserts to resolve duplicates. Warehouse dimensions use natural keys, especially
`uni_code`; facts and bridges reference their resulting surrogate keys.

If a source drop includes an institutional metadata record, it supplies the
official university name and location. Otherwise the source code remains the
stable display fallback until registry metadata is provided; the loader must
not invent a mapping from a known-code list.

## Recurring run behavior

1. Scan eligible raw roots and derive university codes from source metadata
   (currently the folder name). The loader processes all discovered sources,
   not a configured list of institutions.
2. Hash each CSV. Skip unchanged files already present in the staging manifest;
   append new files and transactionally replace only the rows for changed
   files. Raw rows keep `source_file` and `loaded_at`.
3. Run clean transformations. Normalize codes/types/nulls, quarantine rejects,
   and rank duplicate business keys deterministically so reprocessing produces
   the same clean result.
4. Upsert `dim_university` and the other shared dimensions by natural key
   before inserting or upserting facts and bridge rows. A new source code is
   inserted automatically; adding an institution requires no schema or
   university-specific SQL change.
5. Run checks for key uniqueness, source coverage, no orphan foreign keys, and
   source-to-clean/warehouse reconciliation. Check that view rows agree with
   warehouse-driven groupings instead of asserting an expected university
   count.
6. Dashboards and reports group by the dimensions and periods actually present
   in `dw`; new universities and periods appear when their source records are
   successfully loaded.

The production SQL in
[`core/dimensions/04_shared_dimensions.sql`](../core/dimensions/04_shared_dimensions.sql)
unions observed codes across the staging tables and optionally joins
`staging.stg_university_metadata`. A shortened PostgreSQL example is:

```sql
WITH source_codes AS (
    SELECT upper(btrim(uni_code)) AS uni_code FROM staging.stg_applicants
    UNION
    SELECT upper(btrim(uni_code)) FROM staging.stg_faculty
    UNION
    SELECT upper(btrim(uni_code)) FROM staging.stg_university_metadata
), source_metadata AS (
    SELECT upper(btrim(uni_code)) AS uni_code,
           max(nullif(btrim(university_name), '')) AS university_name,
           max(nullif(btrim(city), '')) AS city,
           max(nullif(btrim(province), '')) AS province
    FROM staging.stg_university_metadata
    GROUP BY upper(btrim(uni_code))
)
INSERT INTO dw.dim_university (uni_code, university_name, city, province)
SELECT c.uni_code, coalesce(m.university_name, c.uni_code), m.city, m.province
FROM source_codes c
LEFT JOIN source_metadata m USING (uni_code)
WHERE nullif(c.uni_code, '') IS NOT NULL
ON CONFLICT (uni_code) DO UPDATE
SET university_name = CASE
        WHEN EXCLUDED.university_name <> EXCLUDED.uni_code
        THEN EXCLUDED.university_name
        ELSE dw.dim_university.university_name
    END,
    city = coalesce(EXCLUDED.city, dw.dim_university.city),
    province = coalesce(EXCLUDED.province, dw.dim_university.province);
```

The example omits the other domain staging tables for readability; production
`source_codes` includes each. The business invariant is a natural-key upsert,
not the spelling or number of universities.

**Important release caveat:** the prior committed version had shared-dimension
`DROP TABLE ... CASCADE` statements; the pending core integration change
removes those table drops. Team 01 and Team 07 legacy scripts still contain
shared-dimension drops and must remain excluded from the production pipeline.
Verify the updated pipeline on a safe Neon test database before relying on
recurring execution against persistent data.

The corresponding automated check is data-driven: collect distinct normalized
codes from the staging tables, left-join `dw.dim_university`, and require zero
missing keys. It does not compare the number of institutions to a literal.

The Python loader discovers folders and tracks content hashes, rather than
maintaining a university array:

```python
for source_root in SOURCE_ROOTS:
    for source_dir in sorted(p for p in source_root.iterdir() if p.is_dir()):
        if any((source_dir / filename).is_file() for filename in expected_files):
            uni_code = source_dir.name.strip().upper()
            # Load the discovered CSV with uni_code and source path lineage.
```

## Operations and capacity

Schedule the loader and SQL stages from an orchestrator (or a controlled
recurring job) after source availability checks. Alert on rejected rows,
manifest/load errors, missing required source datasets, and reconciliation
failures. Preserve batch IDs and source file hashes in production deployments
for replay and audit. Scale Neon resources as data volume and concurrent
reporting increase; the schema itself does not impose a fixed institution
count.

For the pre-change locations and assumptions found in this repository, see
[HARDCODE_AUDIT.md](HARDCODE_AUDIT.md).
