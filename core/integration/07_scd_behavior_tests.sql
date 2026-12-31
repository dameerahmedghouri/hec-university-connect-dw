-- Transactional SCD smoke tests against the production dimension tables.
-- All fixture rows are rolled back; no warehouse data remains after this file.
BEGIN;

DO $$
DECLARE
    v_suffix TEXT := substr(md5(txid_current()::text), 1, 10);
    v_uni_code TEXT;
    v_uni_key INT;
    v_program_code TEXT;
    v_program_count BIGINT;
    v_old_key INT;
    v_new_key INT;
    v_old_department TEXT;
    v_previous_department TEXT;
BEGIN
    v_uni_code := 'T' || v_suffix;
    v_program_code := 'T' || v_suffix;

    INSERT INTO dw.dim_university (uni_code, university_name, city, province)
    VALUES (v_uni_code, 'SCD test university', NULL, NULL)
    ON CONFLICT (uni_code) DO UPDATE
    SET university_name = EXCLUDED.university_name
    WHERE dw.dim_university.university_name IS DISTINCT FROM EXCLUDED.university_name;

    SELECT university_key INTO v_uni_key
    FROM dw.dim_university WHERE uni_code = v_uni_code;

    INSERT INTO dw.dim_university (uni_code, university_name, city, province)
    VALUES (v_uni_code, 'Corrected test university', NULL, NULL)
    ON CONFLICT (uni_code) DO UPDATE
    SET university_name = EXCLUDED.university_name
    WHERE dw.dim_university.university_name IS DISTINCT FROM EXCLUDED.university_name;

    IF (SELECT count(*) FROM dw.dim_university WHERE uni_code = v_uni_code) <> 1
       OR (SELECT university_key FROM dw.dim_university WHERE uni_code = v_uni_code) <> v_uni_key
       OR (SELECT university_name FROM dw.dim_university WHERE uni_code = v_uni_code)
          <> 'Corrected test university' THEN
        RAISE EXCEPTION 'SCD Type 1 first-load, rerun, or in-place update failed';
    END IF;

    INSERT INTO dw.dim_program (
        program_code, program_name, department, school_name, degree_level,
        duration_years, total_credit_hours, effective_from, is_current, record_hash
    )
    SELECT v_program_code, 'SCD test program', 'Original department', 'Test school',
           'BS', 4, 120, DATE '1900-01-01', TRUE,
           md5(jsonb_build_array('SCD test program', 'Original department',
               'Test school', 'BS', 4, 120)::text)
    WHERE NOT EXISTS (
        SELECT 1 FROM dw.dim_program
        WHERE program_code = v_program_code AND is_current
    );

    INSERT INTO dw.dim_program (
        program_code, program_name, department, school_name, degree_level,
        duration_years, total_credit_hours, effective_from, is_current, record_hash
    )
    SELECT v_program_code, 'SCD test program', 'Original department', 'Test school',
           'BS', 4, 120, DATE '1900-01-01', TRUE,
           md5(jsonb_build_array('SCD test program', 'Original department',
               'Test school', 'BS', 4, 120)::text)
    WHERE NOT EXISTS (
        SELECT 1 FROM dw.dim_program
        WHERE program_code = v_program_code AND is_current
    );

    SELECT count(*) INTO v_program_count FROM dw.dim_program
    WHERE program_code = v_program_code;
    IF v_program_count <> 1 THEN
        RAISE EXCEPTION 'SCD Type 2 rerun created a duplicate current program';
    END IF;

    SELECT program_key, department INTO v_old_key, v_old_department
    FROM dw.dim_program WHERE program_code = v_program_code AND is_current;

    UPDATE dw.dim_program
    SET effective_to = CURRENT_DATE - 1, is_current = FALSE
    WHERE program_code = v_program_code AND is_current
      AND department IS DISTINCT FROM 'Updated department';

    INSERT INTO dw.dim_program (
        program_code, program_name, department, school_name, degree_level,
        duration_years, total_credit_hours, effective_from, is_current,
        record_hash, previous_department
    )
    SELECT v_program_code, p.program_name, 'Updated department', p.school_name,
           p.degree_level, p.duration_years, p.total_credit_hours,
           CURRENT_DATE, TRUE,
           md5(jsonb_build_array(p.program_name, 'Updated department',
               p.school_name, p.degree_level, p.duration_years,
               p.total_credit_hours)::text),
           p.department
    FROM dw.dim_program p
    WHERE p.program_key = v_old_key
      AND NOT EXISTS (
          SELECT 1 FROM dw.dim_program current_row
          WHERE current_row.program_code = v_program_code AND current_row.is_current
      );

    SELECT program_key, previous_department INTO v_new_key, v_previous_department
    FROM dw.dim_program WHERE program_code = v_program_code AND is_current;

    IF v_new_key = v_old_key OR v_previous_department IS DISTINCT FROM v_old_department
       OR (SELECT count(*) FROM dw.dim_program WHERE program_code = v_program_code) <> 2
       OR (SELECT is_current FROM dw.dim_program WHERE program_key = v_old_key)
       OR (SELECT effective_to FROM dw.dim_program WHERE program_key = v_old_key)
          <> CURRENT_DATE - 1 THEN
        RAISE EXCEPTION 'SCD Type 2 expiry or Type 3 previous_department failed';
    END IF;
END;
$$;

ROLLBACK;

SELECT 'SCD Type 1/2/3 smoke tests passed; fixtures rolled back' AS result;
