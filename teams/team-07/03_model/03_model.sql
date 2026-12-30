-- MODEL LAYER: star schema tables and load cleaned records into dimensions/fact.
CREATE SCHEMA IF NOT EXISTS dw;

DROP TABLE IF EXISTS dw.fact_scholarship_award CASCADE;
DROP TABLE IF EXISTS dw.dim_student CASCADE;
DROP TABLE IF EXISTS dw.dim_university CASCADE;
DROP TABLE IF EXISTS dw.dim_scholarship_program CASCADE;
DROP TABLE IF EXISTS dw.dim_award_status CASCADE;
DROP TABLE IF EXISTS dw.dim_date CASCADE;

-- ---------------------------------------------------------------------
-- DIMENSIONS
-- ---------------------------------------------------------------------

-- Dimension: Scholarship Program (programs wali CSV files se)
CREATE TABLE dw.dim_scholarship_program (
    scholarship_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- surrogate key
    scholarship_id    VARCHAR(10)  NOT NULL UNIQUE,                  -- business key (SC01..)
    scholarship_name  VARCHAR(150) NOT NULL,
    scholarship_type  VARCHAR(30)  NOT NULL,
    funder            VARCHAR(50)  NOT NULL,
    max_amount_pkr    NUMERIC(12,2) NOT NULL CHECK (max_amount_pkr > 0),
    created_at        TIMESTAMP NOT NULL DEFAULT now(),
    updated_at        TIMESTAMP NOT NULL DEFAULT now()
);

-- Dimension: University (award_id / student_id ke prefix se bani)
CREATE TABLE dw.dim_university (
    university_key    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- surrogate key
    university_code   VARCHAR(10)  NOT NULL UNIQUE,                  -- KU, MUET, QAU, NED, NUST
    university_name   VARCHAR(150) NOT NULL,
    city              VARCHAR(50)
);

-- Dimension: Student
CREATE TABLE dw.dim_student (
    student_key       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- surrogate key
    student_id        VARCHAR(30) NOT NULL UNIQUE,                   -- business key (KU-22-00582)
    university_key    INT NOT NULL REFERENCES dw.dim_university(university_key),
    admission_year    SMALLINT NOT NULL CHECK (admission_year BETWEEN 2000 AND 2100)
);

-- Dimension: Award Status
CREATE TABLE dw.dim_award_status (
    status_key        SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- surrogate key
    status_name       VARCHAR(20) NOT NULL UNIQUE,                        -- Approved / Pending / Rejected
    is_final_decision BOOLEAN NOT NULL
);

-- Dimension: Date
CREATE TABLE dw.dim_date (
    date_key          INT PRIMARY KEY,            -- surrogate key (YYYYMMDD)
    full_date         DATE NOT NULL UNIQUE,
    day_of_month      SMALLINT NOT NULL,
    month_number      SMALLINT NOT NULL,
    month_name        VARCHAR(12) NOT NULL,
    quarter_number    SMALLINT NOT NULL,
    calendar_year     SMALLINT NOT NULL,
    fiscal_year       SMALLINT NOT NULL,          -- Pakistan FY: July-June (FY2025 = Jul 2024 - Jun 2025)
    day_name          VARCHAR(12) NOT NULL,
    is_weekend        BOOLEAN NOT NULL
);

-- ---------------------------------------------------------------------
-- FACT
-- ---------------------------------------------------------------------
CREATE TABLE dw.fact_scholarship_award (
    award_key              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,   -- surrogate key
    award_id               VARCHAR(30) NOT NULL UNIQUE,                       -- degenerate dimension (AW-KU-0001)
    student_key            INT      NOT NULL REFERENCES dw.dim_student(student_key),
    university_key         INT      NOT NULL REFERENCES dw.dim_university(university_key),
    scholarship_key        INT      NOT NULL REFERENCES dw.dim_scholarship_program(scholarship_key),
    award_date_key         INT      NOT NULL REFERENCES dw.dim_date(date_key),
    status_key             SMALLINT NOT NULL REFERENCES dw.dim_award_status(status_key),
    amount_awarded_pkr     NUMERIC(12,2) NOT NULL CHECK (amount_awarded_pkr >= 0),
    exceeds_program_max    BOOLEAN NOT NULL,        -- DQ flag: amount > program ki max limit
    source_file            VARCHAR(200),
    loaded_at              TIMESTAMP NOT NULL DEFAULT now()
);

CREATE INDEX ix_fact_student      ON dw.fact_scholarship_award(student_key);
CREATE INDEX ix_fact_university   ON dw.fact_scholarship_award(university_key);
CREATE INDEX ix_fact_scholarship  ON dw.fact_scholarship_award(scholarship_key);
CREATE INDEX ix_fact_date         ON dw.fact_scholarship_award(award_date_key);
CREATE INDEX ix_fact_status       ON dw.fact_scholarship_award(status_key);


BEGIN;
-- ---------------------------------------------------------------------
-- 2. LOAD DIMENSION: dim_scholarship_program (upsert => surrogate key stable)
-- ---------------------------------------------------------------------
INSERT INTO dw.dim_scholarship_program
       (scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr)
SELECT scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr
FROM clean.scholarship_programs_clean
ON CONFLICT (scholarship_id) DO UPDATE
SET scholarship_name = EXCLUDED.scholarship_name,
    scholarship_type = EXCLUDED.scholarship_type,
    funder           = EXCLUDED.funder,
    max_amount_pkr   = EXCLUDED.max_amount_pkr,
    updated_at       = now();

-- ---------------------------------------------------------------------
-- 3. LOAD DIMENSION: dim_award_status (reference data)
-- ---------------------------------------------------------------------
INSERT INTO dw.dim_award_status (status_name, is_final_decision)
VALUES ('Approved', TRUE), ('Pending', FALSE), ('Rejected', TRUE)
ON CONFLICT (status_name) DO NOTHING;

-- ---------------------------------------------------------------------
-- 4. LOAD DIMENSION: dim_university (reference data)
--    Names/cities yahan manually diye hain - zarurat ho to edit kar lein.
-- ---------------------------------------------------------------------
INSERT INTO dw.dim_university (university_code, university_name, city)
VALUES ('KU',   'University of Karachi',                            'Karachi'),
       ('MUET', 'Mehran University of Engineering and Technology',  'Jamshoro'),
       ('QAU',  'Quaid-i-Azam University',                          'Islamabad'),
       ('NED',  'NED University of Engineering and Technology',     'Karachi'),
       ('NUST', 'National University of Sciences and Technology',   'Islamabad')
ON CONFLICT (university_code) DO NOTHING;

-- ---------------------------------------------------------------------
-- 5. CLEAN: scholarship awards
--    - trim + UPPER ids
--    - amount: "75,000" -> 75000
--    - date: dd/mm/yyyy, yyyy-mm-dd, dd-Mon-yyyy -> DATE
--    - status: approved/Approved -> Approved
--    - university_code: award_id ke beech wale part se
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean.scholarship_awards_clean;
CREATE TEMP TABLE clean.scholarship_awards_clean AS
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
            WHEN b.date_txt ~ '^\d{2}/\d{2}/\d{4}$'        THEN dw.safe_to_date(b.date_txt, 'DD/MM/YYYY')
            WHEN b.date_txt ~ '^\d{4}-\d{2}-\d{2}$'        THEN dw.safe_to_date(b.date_txt, 'YYYY-MM-DD')
            WHEN b.date_txt ~ '^\d{1,2}-[A-Za-z]{3}-\d{4}$' THEN dw.safe_to_date(b.date_txt, 'DD-Mon-YYYY')
        END                                                          AS award_date,
        row_number() OVER (PARTITION BY upper(btrim(b.award_id)) ORDER BY b.rn) AS dup_seq
    FROM base b
)
SELECT p.*,
    CASE
        WHEN coalesce(p.award_id,'') = ''                                   THEN 'missing award_id'
        WHEN p.dup_seq > 1                                                  THEN 'duplicate award_id'
        WHEN coalesce(p.student_id,'') !~ '^[A-Z]{2,6}-[0-9]{2}-[0-9]{3,6}$' THEN 'invalid student_id format'
        WHEN NOT EXISTS (SELECT 1 FROM dw.dim_scholarship_program d
                         WHERE d.scholarship_id = p.scholarship_id)         THEN 'unknown scholarship_id'
        WHEN p.amount IS NULL OR p.amount < 0                               THEN 'invalid amount_awarded'
        WHEN p.award_date IS NULL                                           THEN 'invalid award_date'
        WHEN coalesce(p.status_name,'') NOT IN ('Approved','Pending','Rejected') THEN 'invalid status'
        WHEN NOT EXISTS (SELECT 1 FROM dw.dim_university u
                         WHERE u.university_code = p.univ_from_award)       THEN 'unknown university'
        WHEN p.univ_from_award <> p.univ_from_student                       THEN 'university mismatch (award_id vs student_id)'
    END AS reject_reason
FROM parsed p;

-- Rejected awards -> reject table
INSERT INTO clean.etl_rejected_records (source_table, source_file, business_key, reject_reason, raw_record)
SELECT 'scholarship_awards_raw', source_file, award_id, reject_reason, raw_record
FROM clean.scholarship_awards_clean
WHERE reject_reason IS NOT NULL;

-- ---------------------------------------------------------------------
-- 6. LOAD DIMENSION: dim_student (valid awards se distinct students)
-- ---------------------------------------------------------------------
INSERT INTO dw.dim_student (student_id, university_key, admission_year)
SELECT DISTINCT
       a.student_id,
       u.university_key,
       2000 + split_part(a.student_id, '-', 2)::int
FROM clean.scholarship_awards_clean a
JOIN dw.dim_university u ON u.university_code = a.univ_from_award
WHERE a.reject_reason IS NULL
ON CONFLICT (student_id) DO NOTHING;

-- ---------------------------------------------------------------------
-- 7. LOAD DIMENSION: dim_date (data ke min/max saal ke poore calendar years)
-- ---------------------------------------------------------------------
INSERT INTO dw.dim_date
SELECT
    to_char(d, 'YYYYMMDD')::int,
    d::date,
    extract(day     FROM d)::smallint,
    extract(month   FROM d)::smallint,
    trim(to_char(d, 'Month')),
    extract(quarter FROM d)::smallint,
    extract(year    FROM d)::smallint,
    (extract(year FROM d) + CASE WHEN extract(month FROM d) >= 7 THEN 1 ELSE 0 END)::smallint,
    trim(to_char(d, 'Day')),
    extract(isodow FROM d) IN (6, 7)
FROM generate_series(
        (SELECT make_date(extract(year FROM min(award_date))::int, 1, 1)::timestamp  FROM clean.scholarship_awards_clean WHERE reject_reason IS NULL),
        (SELECT make_date(extract(year FROM max(award_date))::int, 12, 31)::timestamp FROM clean.scholarship_awards_clean WHERE reject_reason IS NULL),
        interval '1 day') AS g(d)
ON CONFLICT (date_key) DO NOTHING;

-- ---------------------------------------------------------------------
-- 8. LOAD FACT: fact_scholarship_award (full refresh)
-- ---------------------------------------------------------------------
TRUNCATE dw.fact_scholarship_award RESTART IDENTITY;

INSERT INTO dw.fact_scholarship_award
       (award_id, student_key, university_key, scholarship_key, award_date_key,
        status_key, amount_awarded_pkr, exceeds_program_max, source_file)
SELECT a.award_id,
       st.student_key,
       u.university_key,
       p.scholarship_key,
       to_char(a.award_date, 'YYYYMMDD')::int,
       s.status_key,
       a.amount,
       (a.amount > p.max_amount_pkr),
       a.source_file
FROM clean.scholarship_awards_clean a
JOIN dw.dim_student            st ON st.student_id       = a.student_id
JOIN dw.dim_university         u  ON u.university_code   = a.univ_from_award
JOIN dw.dim_scholarship_program p ON p.scholarship_id    = a.scholarship_id
JOIN dw.dim_award_status       s  ON s.status_name       = a.status_name
WHERE a.reject_reason IS NULL;

-- ---------------------------------------------------------------------
-- 9. RECONCILIATION: staging rows = fact rows + rejected rows (warna rollback)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_stg  BIGINT; v_fact BIGINT; v_rej BIGINT;
BEGIN
    SELECT count(*) INTO v_stg  FROM stg.scholarship_awards_raw;
    SELECT count(*) INTO v_fact FROM dw.fact_scholarship_award;
    SELECT count(*) INTO v_rej  FROM clean.etl_rejected_records WHERE source_table = 'scholarship_awards_raw';
    RAISE NOTICE 'Awards  -> staging: %, fact: %, rejected: %', v_stg, v_fact, v_rej;
    IF v_stg <> v_fact + v_rej THEN
        RAISE EXCEPTION 'Reconciliation fail: staging % <> fact % + rejected %', v_stg, v_fact, v_rej;
    END IF;
END $$;

COMMIT;

