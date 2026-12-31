-- Archived standalone model: the shared `dw.dim_student` is owned by Core.
-- Do not execute this team artifact against the shared Neon warehouse.
DO $$
BEGIN
    RAISE EXCEPTION
        'Team 01 standalone dim_student script is reference-only; use core/integration/run_pipeline.py';
END;
$$;
