-- Team 09: Campus & Hostels — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 09: Facility Types (8 types)
CREATE TABLE dw.dim_facility_type (
    facility_type_key   SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    facility_type_id    VARCHAR(10)  NOT NULL UNIQUE,
    facility_type_name  VARCHAR(120) NOT NULL,
    facility_group      VARCHAR(40)  NOT NULL,
    unit_name           VARCHAR(30)  NOT NULL
);

INSERT INTO dw.dim_facility_type (
    facility_type_id, facility_type_name, facility_group, unit_name
)
SELECT facility_type_id, facility_type_name, facility_group, unit_name
FROM clean.facility_types
ORDER BY facility_type_id;


-- 9. Team 09: fact_facility_snapshot (hostel detail exposed as v_hostel_occupancy)
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_facility_snapshot (
    snapshot_key       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    snapshot_id        VARCHAR(25) NOT NULL UNIQUE,
    university_key     INT         NOT NULL REFERENCES dw.dim_university(university_key),
    facility_type_key  SMALLINT    NOT NULL REFERENCES dw.dim_facility_type(facility_type_key),
    snapshot_year      SMALLINT    NOT NULL,
    units_available    INT         NOT NULL CHECK (units_available >= 0),
    capacity           INT         NOT NULL CHECK (capacity >= 0),
    occupied           INT         NOT NULL CHECK (occupied >= 0),
    CONSTRAINT uq_facility_snapshot UNIQUE (university_key, facility_type_key, snapshot_year)
);

INSERT INTO dw.fact_facility_snapshot (
    snapshot_id, university_key, facility_type_key, snapshot_year,
    units_available, capacity, occupied
)
SELECT
    f.snapshot_id,
    u.university_key,
    ft.facility_type_key,
    f.year,
    f.units_available,
    f.capacity,
    f.occupied
FROM clean.facilities f
JOIN dw.dim_university u     ON u.uni_code = f.uni_code
JOIN dw.dim_facility_type ft ON ft.facility_type_id = f.facility_type_id;

-- -----------------------------------------------------------------------------
