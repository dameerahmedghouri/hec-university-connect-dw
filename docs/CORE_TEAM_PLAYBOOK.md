# HEC University Connect — Core Team Operations & Governance

This playbook describes governance for the integrated Neon PostgreSQL ROLAP
warehouse. The root [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md) is the
release source of truth for architecture, team objects, operational setup,
and current blockers.

## Core Team responsibilities

| Role | Responsibility |
|---|---|
| C1: Project Lead & Architect | Architecture, schema arbitration, delivery milestones, shared dimensions. |
| C2: Data Steward | Natural-key conformance, source metadata, data dictionary. |
| C3: Platform Admin (Cloud & Git) | Neon access, repository protection, permissions, secrets hygiene. |
| C4: QA & Integration Lead | Pull-request review, ordered pipeline verification, release gates. |
| New Core Team member | Manage and integrate Team 09 (Campus & Hostels) and Team 10 (Alumni & Jobs); exact name/handle: **[Name / GitHub Handle]**. |

## Branch and pull-request workflow

Canonical branches are `team-01` through `team-10`, with `main` as the
integrated branch. Use `origin/team-09` and `origin/team-10` as the current
canonical remote refs. `origin/team-10-alumni-employment` is deprecated and
must not be treated as Team 10's release branch.

Teams should limit changes to their own `teams/team-XX/` folder. Core changes
to `core/`, root runbooks, conformed dimensions, and shared integration scripts
are reviewed and merged by the Core Team. Team-folder branches may have
independent history; review actual content diffs and commit ancestry rather
than assuming branch names guarantee synchronization.

## Data and database ownership

- Neon PostgreSQL is the target cloud database.
- Python performs source discovery, extract/load, and ordered SQL
  orchestration. PostgreSQL SQL performs cleaning, modeling, validation, and
  reporting views.
- Source rows land in `staging`; transformations write to `clean`; shared
  dimensions and team facts/bridge are published in `dw`.
- Core owns the conformed `dim_university`, `dim_date`, `dim_student`,
  `dim_program`, and `dim_faculty` contracts. Domain teams reference these
  dimensions and must not drop or recreate them.
- `uni_code` comes from source metadata/folder identity. Do not introduce a
  fixed institution allowlist, fixed university cardinality check, or
  hand-maintained university name mapping.

## Release review checklist

- [ ] Confirm the branch is the canonical team branch and the diff respects
  folder ownership.
- [ ] Confirm production SQL uses PostgreSQL syntax. Label SQLite or BigQuery
  rehearsal/reference material clearly; do not invoke it as a Neon pipeline.
- [ ] Preserve raw lineage and review the staging file manifest/source batch.
- [ ] Check shared-dimension natural keys, idempotent upserts, foreign keys,
  source reconciliation, and the SQL test results.
- [ ] Verify `core/dimensions/04_shared_dimensions.sql` and any team scripts do
  not drop shared dimensions.
- [ ] Run the ordered core pipeline only after checking the exact SQL version
  and database target.
- [ ] Confirm dashboard measures reconcile to `dw` queries and mark sample
  counts as dated snapshot results.
- [ ] Keep `.env`, Neon credentials, generated exports, and private connection
  strings out of Git and review artifacts.

## Known blockers and historical material

The pending core integration change removes shared-dimension table drops from
`core/dimensions/04_shared_dimensions.sql` and uses persistent DDL/upserts.
That change has not been verified in a Neon-backed recurring run. Team 07's
legacy model and Team 01's standalone student-dimension script still drop
shared dimensions; treat those scripts as excluded from the production run
order until fixed or isolated.

Some team SQL and local runners originated as BigQuery/SQLite work. They are
not automatically production-compatible because the repository now targets
Neon. The core pipeline files and their execution order are documented in
[core/integration/README.md](../core/integration/README.md). Historical
submission notes should be retained for provenance but must not be presented
as current run instructions.

## Run and verify

Follow [INTEGRATION_FLOW.md](../INTEGRATION_FLOW.md) to create `.env`, set
`DATABASE_URL`, run `core/integration/run_pipeline.py`, connect Power BI, and
check the warehouse. Never execute a destructive script against a shared
database as part of a routine refresh.
