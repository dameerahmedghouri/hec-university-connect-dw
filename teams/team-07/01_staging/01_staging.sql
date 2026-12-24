-- STAGING LAYER: raw CSV data ko as-is store karta hai.
CREATE SCHEMA IF NOT EXISTS stg;

DROP TABLE IF EXISTS stg.scholarship_programs_raw CASCADE;
CREATE TABLE stg.scholarship_programs_raw (
    source_file TEXT,
    scholarship_id TEXT,
    scholarship_name TEXT,
    scholarship_type TEXT,
    funder TEXT,
    max_amount_pkr TEXT,
    loaded_at TIMESTAMP DEFAULT now()
);

DROP TABLE IF EXISTS stg.scholarship_awards_raw CASCADE;
CREATE TABLE stg.scholarship_awards_raw (
    source_file TEXT,
    award_id TEXT,
    student_id TEXT,
    scholarship_id TEXT,
    amount_awarded TEXT,
    award_date TEXT,
    status TEXT,
    loaded_at TIMESTAMP DEFAULT now()
);
