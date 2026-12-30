-- Team 08: Research & Publications — PostgreSQL Validation Tests (bad_rows must equal 0)
SELECT 'T08_dim_journal_key_unique' AS test,
       count(*) - count(DISTINCT journal_id) AS bad_rows FROM dw.dim_journal
UNION ALL
SELECT 'T08_fact_publication_source_match',
       ABS((SELECT count(*) FROM dw.fact_publication)
           - (SELECT count(*) FROM clean.publications))
UNION ALL
SELECT 'T08_bridge_source_match',
       ABS((SELECT count(*) FROM dw.bridge_paper_author)
           - (SELECT count(*) FROM clean.paper_authors))
UNION ALL
SELECT 'T08_orphan_pub_keys', count(*) FROM dw.fact_publication f LEFT JOIN dw.dim_journal j ON j.journal_key = f.journal_key LEFT JOIN dw.dim_date d ON d.date_key = f.publication_date_key WHERE j.journal_key IS NULL OR d.date_key IS NULL
UNION ALL
SELECT 'T08_orphan_bridge_keys', count(*) FROM dw.bridge_paper_author b LEFT JOIN dw.fact_publication fp ON fp.publication_key = b.publication_key LEFT JOIN dw.dim_faculty fa ON fa.faculty_key = b.faculty_key WHERE fp.publication_key IS NULL OR fa.faculty_key IS NULL;

