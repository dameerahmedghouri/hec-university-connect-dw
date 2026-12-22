-- CLEAN LAYER: normalize, validate, deduplicate; invalid rows go to reject table.
CREATE SCHEMA IF NOT EXISTS clean;

CREATE TABLE IF NOT EXISTS clean.etl_rejected_records (
    reject_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_table VARCHAR(50),
    source_file TEXT,
    business_key TEXT,
    reject_reason TEXT,
    raw_record JSONB,
    rejected_at TIMESTAMP DEFAULT now()
);
TRUNCATE clean.etl_rejected_records RESTART IDENTITY;

CREATE TABLE IF NOT EXISTS clean.university_reference (
    university_code VARCHAR(10) PRIMARY KEY
);
INSERT INTO clean.university_reference (university_code)
VALUES ('KU'), ('MUET'), ('QAU'), ('NED'), ('NUST')
ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION clean.safe_to_date(p_text TEXT, p_fmt TEXT)
RETURNS DATE LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    RETURN to_date(p_text, p_fmt);
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$;

-- Pichle run ke rejects hata do (full refresh)
TRUNCATE clean.etl_rejected_records RESTART IDENTITY;

-- ---------------------------------------------------------------------
-- 1. CLEAN: scholarship programs
--    trim, extra spaces khatam, id UPPER, amount numeric, duplicates
--    (5 files mein same programs hain) ko ek row bana do.
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean.scholarship_programs_base;
CREATE TABLE clean.scholarship_programs_base AS
SELECT
    s.source_file,
    upper(btrim(s.scholarship_id))                                     AS scholarship_id,
    regexp_replace(btrim(s.scholarship_name), '\s+', ' ', 'g')         AS scholarship_name,
    CASE lower(btrim(s.scholarship_type))
        WHEN 'need-based' THEN 'Need-based'
        WHEN 'merit'      THEN 'Merit'
        WHEN 'sports'     THEN 'Sports'
        ELSE btrim(s.scholarship_type)
    END                                                                AS scholarship_type,
    btrim(s.funder)                                                    AS funder,
    CASE WHEN regexp_replace(coalesce(s.max_amount_pkr,''), '[^0-9.]', '', 'g') ~ '^[0-9]+(\.[0-9]+)?$'
         THEN regexp_replace(s.max_amount_pkr, '[^0-9.]', '', 'g')::numeric
    END                                                                AS max_amount_pkr,
    to_jsonb(s)                                                        AS raw_record
FROM stg.scholarship_programs_raw s;

-- Invalid programs rows -> reject table
INSERT INTO clean.etl_rejected_records (source_table, source_file, business_key, reject_reason, raw_record)
SELECT 'scholarship_programs_raw', source_file, scholarship_id,
       CASE
         WHEN coalesce(scholarship_id,'') = ''                          THEN 'missing scholarship_id'
         WHEN coalesce(scholarship_name,'') = ''                        THEN 'missing scholarship_name'
         WHEN coalesce(scholarship_type,'') = ''                        THEN 'missing scholarship_type'
         WHEN coalesce(funder,'') = ''                                  THEN 'missing funder'
         WHEN max_amount_pkr IS NULL OR max_amount_pkr <= 0             THEN 'invalid max_amount_pkr'
       END,
       raw_record
FROM clean.scholarship_programs_base
WHERE coalesce(scholarship_id,'') = '' OR coalesce(scholarship_name,'') = ''
   OR coalesce(scholarship_type,'') = '' OR coalesce(funder,'') = ''
   OR max_amount_pkr IS NULL OR max_amount_pkr <= 0;

-- Valid + de-duplicated (ek scholarship_id = ek row)
DROP TABLE IF EXISTS clean.scholarship_programs_clean;
CREATE TABLE clean.scholarship_programs_clean AS
SELECT DISTINCT ON (scholarship_id)
       scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
FROM clean.scholarship_programs_base
WHERE coalesce(scholarship_id,'') <> '' AND coalesce(scholarship_name,'') <> ''
  AND coalesce(scholarship_type,'') <> '' AND coalesce(funder,'') <> ''
  AND max_amount_pkr > 0
ORDER BY scholarship_id, source_file;


-- ---------------------------------------------------------------------
-- 5. CLEAN: scholarship awards
--    - trim + UPPER ids
--    - amount: "75,000" -> 75000
--    - date: dd/mm/yyyy, yyyy-mm-dd, dd-Mon-yyyy -> DATE
--    - status: approved/Approved -> Approved
--    - university_code: award_id ke beech wale part se
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean.scholarship_awards_clean;
CREATE TABLE clean.scholarship_awards_clean AS
WITH base AS (
    SELECT
        row_number() OVER (ORDER BY s.source_file, s.award_id)       AS rn,
        s.source_file,
        upper(btrim(s.award_id))                                     AS award_id,
        upper(btrim(s.student_id))                                   AS student_id,
        upper(btrim(s.scholarship_id))                               AS scholarship_id,
        regexp_replace(coalesce(s.amount_awarded,''), '[^0-9.]', '', 'g') AS amount_txt,
        btrim(s.award_date)                                          AS date_txt,
        initcap(lower(btrim(s.status)))                              AS status_name,
        to_jsonb(s)                                                  AS raw_record
    FROM stg.scholarship_awards_raw s
),
parsed AS (
    SELECT b.*,
        upper(split_part(b.award_id,   '-', 2))                      AS univ_from_award,
        upper(split_part(b.student_id, '-', 1))                      AS univ_from_student,
        CASE WHEN b.amount_txt ~ '^[0-9]+(\.[0-9]+)?$' THEN b.amount_txt::numeric END AS amount,
        CASE
            WHEN b.date_txt ~ '^\d{2}/\d{2}/\d{4}$'        THEN clean.safe_to_date(b.date_txt, 'DD/MM/YYYY')
            WHEN b.date_txt ~ '^\d{4}-\d{2}-\d{2}$'        THEN clean.safe_to_date(b.date_txt, 'YYYY-MM-DD')
            WHEN b.date_txt ~ '^\d{1,2}-[A-Za-z]{3}-\d{4}$' THEN clean.safe_to_date(b.date_txt, 'DD-Mon-YYYY')
        END                                                          AS award_date,
        row_number() OVER (PARTITION BY upper(btrim(b.award_id)) ORDER BY b.rn) AS dup_seq
    FROM base b
)
SELECT p.*,
    CASE
        WHEN coalesce(p.award_id,'') = ''                                   THEN 'missing award_id'
        WHEN p.dup_seq > 1                                                  THEN 'duplicate award_id'
        WHEN coalesce(p.student_id,'') !~ '^[A-Z]{2,6}-[0-9]{2}-[0-9]{3,6}$' THEN 'invalid student_id format'
        WHEN NOT EXISTS (SELECT 1 FROM clean.scholarship_programs_clean d
                         WHERE d.scholarship_id = p.scholarship_id)         THEN 'unknown scholarship_id'
        WHEN p.amount IS NULL OR p.amount < 0                               THEN 'invalid amount_awarded'
        WHEN p.award_date IS NULL                                           THEN 'invalid award_date'
        WHEN coalesce(p.status_name,'') NOT IN ('Approved','Pending','Rejected') THEN 'invalid status'
        WHEN NOT EXISTS (SELECT 1 FROM clean.university_reference u
                         WHERE u.university_code = p.univ_from_award)       THEN 'unknown university'
        WHEN p.univ_from_award <> p.univ_from_student                       THEN 'university mismatch (award_id vs student_id)'
    END AS reject_reason
FROM parsed p;

-- Rejected awards -> reject table
INSERT INTO dw.etl_rejected_records (source_table, source_file, business_key, reject_reason, raw_record)
SELECT 'scholarship_awards_raw', source_file, award_id, reject_reason, raw_record
FROM clean.scholarship_awards_clean
WHERE reject_reason IS NOT NULL;


