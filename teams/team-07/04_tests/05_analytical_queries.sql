-- OPTIONAL REPORTING QUERIES: business analysis on the modeled star schema.
-- =====================================================================
-- 04_analytical_queries.sql
-- Star schema par business queries (dw schema)
-- =====================================================================

-- Q1. Overview: total awards, approved amount, approval rate
SELECT count(*)                                                       AS total_awards,
       count(*) FILTER (WHERE s.status_name = 'Approved')             AS approved,
       count(*) FILTER (WHERE s.status_name = 'Pending')              AS pending,
       count(*) FILTER (WHERE s.status_name = 'Rejected')             AS rejected,
       sum(f.amount_awarded_pkr) FILTER (WHERE s.status_name = 'Approved') AS total_approved_pkr,
       round(100.0 * count(*) FILTER (WHERE s.status_name = 'Approved') / count(*), 2) AS approval_rate_pct
FROM dw.fact_scholarship_award f
JOIN dw.dim_award_status s USING (status_key);

-- Q2. University-wise approved scholarships
SELECT u.university_code, u.university_name, u.city,
       count(*) FILTER (WHERE s.status_name = 'Approved')                    AS approved_awards,
       coalesce(sum(f.amount_awarded_pkr) FILTER (WHERE s.status_name = 'Approved'), 0) AS approved_amount_pkr,
       round(avg(f.amount_awarded_pkr) FILTER (WHERE s.status_name = 'Approved'), 2)     AS avg_approved_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_university   u USING (university_key)
JOIN dw.dim_award_status s USING (status_key)
GROUP BY u.university_code, u.university_name, u.city
ORDER BY approved_amount_pkr DESC;

-- Q3. Scholarship program-wise performance
SELECT p.scholarship_id, p.scholarship_name, p.scholarship_type, p.funder,
       count(*)                                                      AS total_awards,
       count(*) FILTER (WHERE s.status_name = 'Approved')            AS approved,
       sum(f.amount_awarded_pkr) FILTER (WHERE s.status_name = 'Approved') AS approved_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_scholarship_program p USING (scholarship_key)
JOIN dw.dim_award_status        s USING (status_key)
GROUP BY p.scholarship_id, p.scholarship_name, p.scholarship_type, p.funder
ORDER BY approved_amount_pkr DESC NULLS LAST;

-- Q4. Funder-wise approved amount
SELECT p.funder,
       count(*) FILTER (WHERE s.status_name = 'Approved')            AS approved_awards,
       sum(f.amount_awarded_pkr) FILTER (WHERE s.status_name = 'Approved') AS approved_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_scholarship_program p USING (scholarship_key)
JOIN dw.dim_award_status        s USING (status_key)
GROUP BY p.funder
ORDER BY approved_amount_pkr DESC NULLS LAST;

-- Q5. Year-wise aur quarter-wise trend
SELECT d.calendar_year, d.quarter_number,
       count(*)                                  AS awards,
       sum(f.amount_awarded_pkr)                 AS total_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_date d ON d.date_key = f.award_date_key
GROUP BY d.calendar_year, d.quarter_number
ORDER BY d.calendar_year, d.quarter_number;

-- Q6. Fiscal year (July-June) summary
SELECT d.fiscal_year,
       count(*)                  AS awards,
       sum(f.amount_awarded_pkr) AS total_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_date d ON d.date_key = f.award_date_key
GROUP BY d.fiscal_year
ORDER BY d.fiscal_year;

-- Q7. Monthly trend with running total
SELECT d.calendar_year, d.month_number, d.month_name,
       sum(f.amount_awarded_pkr) AS monthly_amount_pkr,
       sum(sum(f.amount_awarded_pkr)) OVER (ORDER BY d.calendar_year, d.month_number) AS running_total_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_date d ON d.date_key = f.award_date_key
GROUP BY d.calendar_year, d.month_number, d.month_name
ORDER BY d.calendar_year, d.month_number;

-- Q8. Cross-tab: university x status
SELECT u.university_code,
       count(*) FILTER (WHERE s.status_name = 'Approved') AS approved,
       count(*) FILTER (WHERE s.status_name = 'Pending')  AS pending,
       count(*) FILTER (WHERE s.status_name = 'Rejected') AS rejected
FROM dw.fact_scholarship_award f
JOIN dw.dim_university   u USING (university_key)
JOIN dw.dim_award_status s USING (status_key)
GROUP BY u.university_code
ORDER BY u.university_code;

-- Q9. Scholarship type (Merit / Need-based / Sports) x university
SELECT u.university_code, p.scholarship_type,
       count(*) AS awards, sum(f.amount_awarded_pkr) AS total_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_university          u USING (university_key)
JOIN dw.dim_scholarship_program p USING (scholarship_key)
GROUP BY u.university_code, p.scholarship_type
ORDER BY u.university_code, p.scholarship_type;

-- Q10. Har university ke top 3 students (approved amount ke hisaab se) - window function
SELECT *
FROM (
    SELECT u.university_code, st.student_id,
           sum(f.amount_awarded_pkr) AS approved_amount_pkr,
           count(*)                  AS approved_awards,
           rank() OVER (PARTITION BY u.university_code ORDER BY sum(f.amount_awarded_pkr) DESC) AS rnk
    FROM dw.fact_scholarship_award f
    JOIN dw.dim_student      st USING (student_key)
    JOIN dw.dim_university   u  ON u.university_key = f.university_key
    JOIN dw.dim_award_status s  USING (status_key)
    WHERE s.status_name = 'Approved'
    GROUP BY u.university_code, st.student_id
) t
WHERE rnk <= 3
ORDER BY university_code, rnk, student_id;

-- Q11. Students jinhein ek se zyada approved scholarships mili
SELECT st.student_id, u.university_code,
       count(*) AS approved_awards, sum(f.amount_awarded_pkr) AS total_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_student      st USING (student_key)
JOIN dw.dim_university   u  ON u.university_key = f.university_key
JOIN dw.dim_award_status s  USING (status_key)
WHERE s.status_name = 'Approved'
GROUP BY st.student_id, u.university_code
HAVING count(*) > 1
ORDER BY approved_awards DESC, total_pkr DESC;

-- Q12. Admission batch (year) ke hisaab se awards
SELECT st.admission_year, count(*) AS awards, sum(f.amount_awarded_pkr) AS total_amount_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_student st USING (student_key)
GROUP BY st.admission_year
ORDER BY st.admission_year;

-- Q13. Awards jo program ki max limit se zyada hain (audit report)
SELECT f.award_id, u.university_code, st.student_id, p.scholarship_id, p.max_amount_pkr,
       f.amount_awarded_pkr, f.amount_awarded_pkr - p.max_amount_pkr AS excess_pkr
FROM dw.fact_scholarship_award f
JOIN dw.dim_scholarship_program p USING (scholarship_key)
JOIN dw.dim_university          u ON u.university_key = f.university_key
JOIN dw.dim_student             st ON st.student_key  = f.student_key
WHERE f.exceeds_program_max
ORDER BY excess_pkr DESC, f.award_id;

-- Q14. Har university ka share (%) total approved amount mein
SELECT u.university_code,
       sum(f.amount_awarded_pkr) AS approved_amount_pkr,
       round(100.0 * sum(f.amount_awarded_pkr) / sum(sum(f.amount_awarded_pkr)) OVER (), 2) AS share_pct
FROM dw.fact_scholarship_award f
JOIN dw.dim_university   u USING (university_key)
JOIN dw.dim_award_status s USING (status_key)
WHERE s.status_name = 'Approved'
GROUP BY u.university_code
ORDER BY share_pct DESC;

-- Q15. Weekend par diye gaye awards
SELECT d.day_name, count(*) AS awards
FROM dw.fact_scholarship_award f
JOIN dw.dim_date d ON d.date_key = f.award_date_key
GROUP BY d.day_name, d.is_weekend
ORDER BY count(*) DESC;
