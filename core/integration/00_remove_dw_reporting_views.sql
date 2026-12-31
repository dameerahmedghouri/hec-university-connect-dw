-- Remove deprecated reporting views from the shared warehouse.
-- RESTRICT prevents deleting any dependent database object.
DROP VIEW IF EXISTS dw.v_alumni_employment_summary RESTRICT;
DROP VIEW IF EXISTS dw.v_fee_collection_summary RESTRICT;
DROP VIEW IF EXISTS dw.v_university_executive_summary RESTRICT;
DROP VIEW IF EXISTS dw.v_program_dashboard RESTRICT;
DROP VIEW IF EXISTS dw.v_facility_ratios RESTRICT;
DROP VIEW IF EXISTS dw.v_hostel_occupancy RESTRICT;
