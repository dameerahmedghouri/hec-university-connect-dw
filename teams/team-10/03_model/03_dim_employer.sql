-- E000 is the non-placement member, never counted as a hiring company.
CREATE OR REPLACE TABLE t10_dev.dim_employer AS
SELECT DISTINCT employer_id, employer_name, industry, city, employer_size
FROM t10_dev.clean_employers;
