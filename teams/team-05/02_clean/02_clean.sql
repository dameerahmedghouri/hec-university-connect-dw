-- Team 05: Exams & Grades — Canonical PostgreSQL Clean Layer
-- Requires helper functions from core/integration/03_clean_layer.sql
CREATE SCHEMA IF NOT EXISTS clean;

-- 5. Team 05: Grade Scale & Exam Marks
-- -----------------------------------------------------------------------------
DROP TABLE IF EXISTS clean.grade_scale CASCADE;
CREATE TABLE clean.grade_scale AS
SELECT DISTINCT ON (upper(btrim(grade_code)))
    upper(btrim(grade_code))                           AS grade_code,
    clean.safe_parse_numeric(min_marks)::smallint      AS min_marks,
    clean.safe_parse_numeric(max_marks)::smallint      AS max_marks,
    clean.safe_parse_numeric(grade_points)::numeric(4,2) AS grade_points,
    upper(btrim(result_status))                        AS result_status
FROM staging.stg_grade_scale
ORDER BY upper(btrim(grade_code)), uni_code;

ALTER TABLE clean.grade_scale ADD PRIMARY KEY (grade_code);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, notes)
SELECT 'grade_scale',
       (SELECT count(*) FROM staging.stg_grade_scale),
       (SELECT count(*) FROM clean.grade_scale),
       0, 'Conformed 10 global grade bands across 5 universities';

DROP TABLE IF EXISTS clean.exam_marks CASCADE;
CREATE TABLE clean.exam_marks AS
WITH parsed AS (
    SELECT
        upper(btrim(uni_code))                                       AS uni_code,
        source_file,
        upper(btrim(result_id))                                      AS result_id,
        upper(btrim(student_id))                                     AS student_id,
        upper(btrim(course_code))                                    AS course_code,
        clean.normalize_semester(semester)                           AS semester_code,
        clean.safe_parse_date(exam_date)                             AS exam_date,
        clean.safe_parse_numeric(midterm)::numeric(5,2)              AS midterm_raw,
        LEAST(GREATEST(clean.safe_parse_numeric(midterm), 0), 30)::numeric(5,2)
                                                                     AS midterm_marks,
        (clean.safe_parse_numeric(midterm) > 30)                     AS midterm_capped_flag,
        clean.safe_parse_numeric(final)::numeric(5,2)                AS final_marks,
        (NULLIF(btrim(final), '') IS NULL)                           AS final_absent_flag,
        LEAST(GREATEST(clean.safe_parse_numeric(assignment), 0), 20)::numeric(5,2)
                                                                     AS assignment_marks,
        row_number() OVER (
            PARTITION BY upper(btrim(student_id)), upper(btrim(course_code)), clean.normalize_semester(semester)
            ORDER BY clean.safe_parse_date(exam_date) DESC NULLS LAST, upper(btrim(result_id)) DESC
        )                                                            AS rn,
        to_jsonb(s)                                                  AS raw_record
    FROM staging.stg_exam_marks s
)
SELECT
    p.uni_code, p.source_file, p.result_id, p.student_id, p.course_code,
    p.semester_code, p.exam_date,
    p.midterm_raw, p.midterm_marks, p.midterm_capped_flag,
    p.final_marks, p.final_absent_flag, p.assignment_marks,
    ROUND(p.midterm_marks + COALESCE(p.final_marks, 0) + p.assignment_marks, 2)::numeric(5,2)
        AS total_marks,
    p.rn, p.raw_record
FROM parsed p;

INSERT INTO clean.etl_rejected_records (source_table, uni_code, source_file, business_key, reject_reason, raw_record)
SELECT 'stg_exam_marks', uni_code, source_file, result_id,
       'duplicate attempt for (student_id, course_code, semester_code) - retained latest exam_date', raw_record
FROM clean.exam_marks
WHERE rn > 1;

DELETE FROM clean.exam_marks WHERE rn > 1;
ALTER TABLE clean.exam_marks DROP COLUMN rn, DROP COLUMN raw_record;
ALTER TABLE clean.exam_marks ADD PRIMARY KEY (result_id);

INSERT INTO clean.etl_audit_log (table_name, staging_rows, clean_rows, rejected_rows, flagged_rows, notes)
SELECT 'exam_marks',
       (SELECT count(*) FROM staging.stg_exam_marks),
       (SELECT count(*) FROM clean.exam_marks),
       (SELECT count(*) FROM clean.etl_rejected_records WHERE source_table = 'stg_exam_marks'),
       (SELECT count(*) FROM clean.exam_marks WHERE midterm_capped_flag OR final_absent_flag),
       'Deduped to 9,444 unique (student,course,semester) keeping latest exam_date; capped midterm>30 & flagged blank finals';

-- -----------------------------------------------------------------------------
