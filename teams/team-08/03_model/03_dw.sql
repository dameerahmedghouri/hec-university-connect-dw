-- Team 08: Research & Publications — Canonical PostgreSQL DW Model
-- Shared dimensions (dim_university, dim_date, dim_student, dim_program, dim_faculty)
-- are owned by core/dimensions/04_shared_dimensions.sql and are NOT dropped here.
-- Run full idempotent build via: .venv/bin/python core/integration/run_pipeline.py

-- Team 08: Journals (10 journals)
CREATE TABLE dw.dim_journal (
    journal_key   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    journal_id    VARCHAR(10)  NOT NULL UNIQUE,
    journal_name  VARCHAR(200) NOT NULL,
    publisher     VARCHAR(120) NOT NULL,
    country       VARCHAR(60)  NOT NULL,
    quartile      VARCHAR(5)   NOT NULL CHECK (quartile IN ('Q1', 'Q2', 'Q3', 'Q4'))
);

INSERT INTO dw.dim_journal (journal_id, journal_name, publisher, country, quartile)
SELECT journal_id, journal_name, publisher, country, quartile
FROM clean.journals
ORDER BY journal_id;


-- 8. Team 08: fact_publication & bridge_paper_author
-- -----------------------------------------------------------------------------
CREATE TABLE dw.fact_publication (
    publication_key             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    paper_id                    VARCHAR(25)  NOT NULL UNIQUE,
    university_key              INT          NOT NULL REFERENCES dw.dim_university(university_key),
    journal_key                 INT          NOT NULL REFERENCES dw.dim_journal(journal_key),
    publication_date_key        INT          NOT NULL REFERENCES dw.dim_date(date_key),
    paper_title                 TEXT         NOT NULL,
    citations_count             INT          NOT NULL CHECK (citations_count >= 0),
    impact_factor               NUMERIC(6,3),
    missing_impact_factor_flag  BOOLEAN      NOT NULL,
    author_count                SMALLINT     NOT NULL CHECK (author_count > 0)
);

INSERT INTO dw.fact_publication (
    paper_id, university_key, journal_key, publication_date_key,
    paper_title, citations_count, impact_factor, missing_impact_factor_flag, author_count
)
SELECT
    pub.paper_id,
    u.university_key,
    j.journal_key,
    clean.to_date_key(pub.publication_date),
    pub.paper_title,
    pub.citations_count,
    pub.impact_factor,
    pub.missing_impact_factor_flag,
    pub.author_count
FROM clean.publications pub
JOIN dw.dim_university u ON u.uni_code = pub.uni_code
JOIN dw.dim_journal j    ON j.journal_id = pub.journal_id;

CREATE INDEX ix_fact_pub_uni ON dw.fact_publication(university_key);
CREATE INDEX ix_fact_pub_jrn ON dw.fact_publication(journal_key);

-- 1 Bridge Table: M:N publications <-> faculty
CREATE TABLE dw.bridge_paper_author (
    publication_key  BIGINT   NOT NULL REFERENCES dw.fact_publication(publication_key),
    faculty_key      INT      NOT NULL REFERENCES dw.dim_faculty(faculty_key),
    author_order     SMALLINT NOT NULL CHECK (author_order > 0),
    PRIMARY KEY (publication_key, faculty_key)
);

INSERT INTO dw.bridge_paper_author (publication_key, faculty_key, author_order)
SELECT
    fp.publication_key,
    f.faculty_key,
    pa.author_order
FROM clean.paper_authors pa
JOIN dw.fact_publication fp ON fp.paper_id = pa.paper_id
JOIN dw.dim_faculty f       ON f.faculty_id = pa.faculty_id;

-- -----------------------------------------------------------------------------
