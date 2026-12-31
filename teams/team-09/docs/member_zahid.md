# Member Task - Zahid

> Historical student task assignment. Current integration ownership and
> production instructions are in the
> [master integration flow](../../../INTEGRATION_FLOW.md).

## Primary Area
Dimensional model development.

## Assigned Work
1. Build `dim_facility_type` in `teams/team-09/03_model/`.
2. Build `fact_facility_snapshot` with proper foreign keys and measures.
3. Define utilization as a Power BI measure over `fact_facility_snapshot` (capacity vs. occupied); Power BI does not load or depend on the SQL view.
4. Define and document fact table grain clearly.
5. Validate joins with shared standards and domain keys.
6. Handover model scripts to Sajjad for testing.

## Deliverables
- Model DDL/DML scripts for dimension, fact, and view
- Grain and key mapping notes
