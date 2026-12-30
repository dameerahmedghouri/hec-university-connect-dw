-- 02_CLEANING.SQL
-- Creates cleaned tables and a reject log. Source staging tables remain unchanged.

CREATE SCHEMA IF NOT EXISTS fee_dw;

DROP TABLE IF EXISTS fee_dw.reject_fee_challans;
CREATE TABLE fee_dw.reject_fee_challans (
    reject_reason TEXT,
    challan_no TEXT,
    student_id TEXT,
    fee_type_id TEXT,
    amount_due TEXT,
    due_date TEXT,
    semester TEXT,
    source_file TEXT,
    rejected_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DROP TABLE IF EXISTS fee_dw.reject_fee_types;
CREATE TABLE fee_dw.reject_fee_types (
    reject_reason TEXT,
    fee_type_id TEXT,
    fee_type_name TEXT,
    fee_category TEXT,
    is_refundable_flag TEXT,
    source_file TEXT,
    rejected_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DROP TABLE IF EXISTS fee_dw.clean_fee_types;
CREATE TABLE fee_dw.clean_fee_types AS
WITH normalized AS (
    SELECT
      UPPER(NULLIF(BTRIM(fee_type_id), '')) AS fee_type_id,
      INITCAP(REGEXP_REPLACE(BTRIM(COALESCE(fee_type_name,'')), '\s+', ' ', 'g')) AS fee_type_name,
      INITCAP(REGEXP_REPLACE(BTRIM(COALESCE(fee_category,'')), '\s+', ' ', 'g')) AS fee_category,
      NULLIF(BTRIM(is_refundable_flag), '') AS refundable_text,
      COALESCE(source_file,'unknown') AS source_file,
      ROW_NUMBER() OVER (
        PARTITION BY UPPER(NULLIF(BTRIM(fee_type_id), ''))
        ORDER BY loaded_at
      ) AS rn
    FROM fee_dw.stg_fee_types
),
validated AS (
    SELECT *,
      CASE
        WHEN fee_type_id IS NULL THEN 'Missing fee_type_id'
        WHEN fee_type_name = '' THEN 'Missing fee_type_name'
        WHEN fee_category = '' THEN 'Missing fee_category'
        WHEN refundable_text NOT IN ('0','1') OR refundable_text IS NULL
          THEN 'Invalid is_refundable_flag (expected 0 or 1)'
        WHEN rn > 1 THEN 'Duplicate fee_type_id'
      END AS problem
    FROM normalized
)
SELECT fee_type_id, fee_type_name, fee_category,
       refundable_text::SMALLINT AS is_refundable_flag,
       source_file
FROM validated
WHERE problem IS NULL;

INSERT INTO fee_dw.reject_fee_types
(reject_reason, fee_type_id, fee_type_name, fee_category, is_refundable_flag, source_file)
SELECT
  CASE
    WHEN NULLIF(BTRIM(fee_type_id),'') IS NULL THEN 'Missing fee_type_id'
    WHEN NULLIF(BTRIM(fee_type_name),'') IS NULL THEN 'Missing fee_type_name'
    WHEN NULLIF(BTRIM(fee_category),'') IS NULL THEN 'Missing fee_category'
    WHEN NULLIF(BTRIM(is_refundable_flag),'') NOT IN ('0','1')
      OR NULLIF(BTRIM(is_refundable_flag),'') IS NULL
      THEN 'Invalid is_refundable_flag'
    ELSE 'Duplicate fee_type_id'
  END,
  fee_type_id, fee_type_name, fee_category, is_refundable_flag, source_file
FROM (
  SELECT s.*,
    ROW_NUMBER() OVER (
      PARTITION BY UPPER(NULLIF(BTRIM(fee_type_id),''))
      ORDER BY loaded_at
    ) rn
  FROM fee_dw.stg_fee_types s
) x
WHERE NULLIF(BTRIM(fee_type_id),'') IS NULL
   OR NULLIF(BTRIM(fee_type_name),'') IS NULL
   OR NULLIF(BTRIM(fee_category),'') IS NULL
   OR NULLIF(BTRIM(is_refundable_flag),'') NOT IN ('0','1')
   OR NULLIF(BTRIM(is_refundable_flag),'') IS NULL
   OR rn > 1;

-- Normalize challan values: remove commas from amounts, trim whitespace,
-- standardize IDs/semester, validate dates and amounts, and remove duplicate challan_no.
DROP TABLE IF EXISTS fee_dw.clean_fee_challans;
CREATE TABLE fee_dw.clean_fee_challans AS
WITH normalized AS (
  SELECT
    UPPER(NULLIF(BTRIM(challan_no),'')) AS challan_no,
    UPPER(NULLIF(BTRIM(student_id),'')) AS student_id,
    UPPER(NULLIF(BTRIM(fee_type_id),'')) AS fee_type_id,
    REPLACE(REGEXP_REPLACE(BTRIM(COALESCE(amount_due,'')), '\s+', '', 'g'), ',', '') AS amount_text,
    NULLIF(BTRIM(due_date),'') AS due_date_text,
    REGEXP_REPLACE(BTRIM(COALESCE(semester,'')), '\s+', '', 'g') AS semester,
    COALESCE(source_file,'unknown') AS source_file,
    loaded_at,
    ROW_NUMBER() OVER (
      PARTITION BY UPPER(NULLIF(BTRIM(challan_no),''))
      ORDER BY loaded_at
    ) AS rn
  FROM fee_dw.stg_fee_challans
),
typed AS (
  SELECT *,
    CASE WHEN amount_text ~ '^[0-9]+(\.[0-9]{1,2})?$'
         THEN amount_text::NUMERIC(12,2) END AS amount_num,
    CASE WHEN due_date_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         THEN TO_DATE(due_date_text,'YYYY-MM-DD') END AS due_date_val
  FROM normalized
),
validated AS (
  SELECT *,
    CASE
      WHEN challan_no IS NULL THEN 'Missing challan_no'
      WHEN student_id IS NULL THEN 'Missing student_id'
      WHEN fee_type_id IS NULL THEN 'Missing fee_type_id'
      WHEN amount_text = '' OR amount_num IS NULL THEN 'Invalid amount_due'
      WHEN amount_num <= 0 THEN 'amount_due must be greater than zero'
      WHEN due_date_val IS NULL THEN 'Invalid or missing due_date (expected YYYY-MM-DD)'
      WHEN semester = '' THEN 'Missing semester'
      WHEN rn > 1 THEN 'Duplicate challan_no'
    END AS problem
  FROM typed
)
SELECT challan_no, student_id, fee_type_id, amount_num AS amount_due,
       due_date_val AS due_date, semester, source_file
FROM validated
WHERE problem IS NULL;

-- Record rejected rows with a reason (including duplicates).
INSERT INTO fee_dw.reject_fee_challans
(reject_reason, challan_no, student_id, fee_type_id, amount_due, due_date, semester, source_file)
WITH normalized AS (
  SELECT s.*,
    UPPER(NULLIF(BTRIM(challan_no),'')) AS c_no,
    UPPER(NULLIF(BTRIM(student_id),'')) AS s_id,
    UPPER(NULLIF(BTRIM(fee_type_id),'')) AS f_id,
    REPLACE(REGEXP_REPLACE(BTRIM(COALESCE(amount_due,'')), '\s+', '', 'g'), ',', '') AS amt,
    NULLIF(BTRIM(due_date),'') AS dt,
    ROW_NUMBER() OVER (
      PARTITION BY UPPER(NULLIF(BTRIM(challan_no),''))
      ORDER BY loaded_at
    ) rn
  FROM fee_dw.stg_fee_challans s
)
SELECT
 CASE
  WHEN c_no IS NULL THEN 'Missing challan_no'
  WHEN s_id IS NULL THEN 'Missing student_id'
  WHEN f_id IS NULL THEN 'Missing fee_type_id'
  WHEN amt !~ '^[0-9]+(\.[0-9]{1,2})?$' THEN 'Invalid amount_due'
  WHEN amt ~ '^[0-9]+(\.[0-9]{1,2})?$' AND amt::NUMERIC <= 0 THEN 'amount_due must be greater than zero'
  WHEN dt IS NULL OR dt !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN 'Invalid or missing due_date'
  WHEN NULLIF(BTRIM(semester),'') IS NULL THEN 'Missing semester'
  WHEN rn > 1 THEN 'Duplicate challan_no'
 END,
 challan_no, student_id, fee_type_id, amount_due, due_date, semester, source_file
FROM normalized
WHERE c_no IS NULL OR s_id IS NULL OR f_id IS NULL
   OR amt !~ '^[0-9]+(\.[0-9]{1,2})?$'
   OR (amt ~ '^[0-9]+(\.[0-9]{1,2})?$' AND amt::NUMERIC <= 0)
   OR dt IS NULL OR dt !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
   OR NULLIF(BTRIM(semester),'') IS NULL OR rn > 1;

-- Referential integrity rejects: fee_type_id must exist in cleaned fee types.
INSERT INTO fee_dw.reject_fee_challans
(reject_reason, challan_no, student_id, fee_type_id, amount_due, due_date, semester, source_file)
SELECT 'Unknown fee_type_id (not found in fee types)', c.challan_no,
       c.student_id, c.fee_type_id, c.amount_due::TEXT, c.due_date::TEXT,
       c.semester, c.source_file
FROM fee_dw.clean_fee_challans c
LEFT JOIN fee_dw.clean_fee_types t USING (fee_type_id)
WHERE t.fee_type_id IS NULL;

DELETE FROM fee_dw.clean_fee_challans c
WHERE NOT EXISTS (
  SELECT 1 FROM fee_dw.clean_fee_types t
  WHERE t.fee_type_id = c.fee_type_id
);

-- Cleaning report
SELECT 'fee_types_stage' AS check_name, COUNT(*) AS rows FROM fee_dw.stg_fee_types
UNION ALL SELECT 'fee_types_clean', COUNT(*) FROM fee_dw.clean_fee_types
UNION ALL SELECT 'fee_types_rejected', COUNT(*) FROM fee_dw.reject_fee_types
UNION ALL SELECT 'challans_stage', COUNT(*) FROM fee_dw.stg_fee_challans
UNION ALL SELECT 'challans_clean', COUNT(*) FROM fee_dw.clean_fee_challans
UNION ALL SELECT 'challans_rejected', COUNT(*) FROM fee_dw.reject_fee_challans;
