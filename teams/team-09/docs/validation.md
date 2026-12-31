# Data dictionary and validation report

> Historical Team 09 sample and local QA report. SQLite adaptation results
> below are not Neon execution evidence. Team 09 integration is managed by
> Core Team member **[Name / GitHub Handle]**. See the
> [master integration flow](../../../INTEGRATION_FLOW.md) for the current
> PostgreSQL contract and open release blockers.

Historical source baseline — team-09 at 7f8e758. The recorded counts and
institution examples below describe that snapshot only; they are not validation
requirements or limits for future source drops. Current checks reconcile
warehouse rows to whatever source batches are discovered.

## How the data moves

- t09_stg holds facility_types, facilities and hostel_occupancy. All CSV fields remain strings. uni_code comes from the folder. The loader checks headers and widths.
- t09_dev.clean_facility_types, clean_facilities and clean_hostels trim strings, standardize identifiers, groups and hostel names to uppercase, lowercase unit labels and parse integer measures. Display names retain source spelling. Identical normalized rows collapse. Missing or invalid values, conflicting keys and orphan references stop the build. No imputation or capping.
- dim_facility_type has one row per facility_type_id. facility_type_name describes the facility, facility_group groups similar types and unit_name labels units_available.
- fact_facility_snapshot has one snapshot_id per uni_code, year and facility_type_id. The type ID references the dimension. units_available counts physical units, capacity measures available places and occupied counts places in use.
- fact_hostel_occupancy has one row per uni_code, year and hostel_name. rooms counts rooms, capacity counts beds and students_living counts residents. Both facts use January 1 as a reporting key (YYYY0101), since no exact observation date is supplied. uni_code and date_key are integration fields for the core team. Keys are checked in SQL. Shared dimensions are outside this package.
- Historical view logic is not part of the active Neon model. Calculate facility utilization from `dw.fact_facility_snapshot` as total occupied divided by total capacity; use `NULL` for zero capacity. Hostel detail remains in `clean.hostel_occupancy` and has no `dw` base fact.

## Local QA

Passed 7 cleaning and 9 model/source assertions via SQLite adaptation. The local runner translates dataset names, casts, division, DDL and assertions. Native BigQuery execution and lead sign-off remain pending.

| Check | Observed |
|---|---|
| Catalog | 40 source rows, 8 unique type IDs |
| Facility snapshots | 160 unique IDs, 0 unmatched types |
| Facility control sums | 253,877 capacity and 205,763 occupied |
| Named hostels | 60 records, 20 campus-year summaries |
| Hostel control sums | 6,287 rooms, 12,574 beds and 10,388 residents |
| Negative tests | Unknown type, malformed capacity, overfull hostel, inconsistent type, blank hostel and conflicting snapshot all rejected |
| Ratio examples | KU FS-KU-0001 gives 934 / 1,118. QAU 2025 gives 562 / 654. Zero denominator returns NULL. |

The historical control sums check data movement only. They combine snapshots
over time and are unsuitable as current headcounts. Runtime checks are
data-driven and do not require new-year edits.

## Dashboard handoff

FT04 capacity differs from named hostel beds in all 20 campus-years. The exports do not explain the difference. Keep them separate and confirm coverage with the data owner. Use named hostels for bed KPIs. For 2025, 2,353 residents occupied 2,938 beds, leaving 585 vacant. QAU had the highest occupancy at 85.93%.

Filter to one year. Compare facilities within a type, and recompute grouped ratios as sum of occupied divided by sum of capacity. For hostels use sum of residents divided by sum of beds. Format as percentages. Never average campus percentages or add physical units of different kinds.
