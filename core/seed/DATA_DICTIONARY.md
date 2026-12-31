# HEC University Connect - Raw University Data Dictionary

This document details the operational transactional datasets received from
participating universities and stored under:
```text
data/universities/<university_code>/
teams/team-*/data/raw/<university_code>/
```

For the full integrated architecture, ownership, and current release status,
see the root [INTEGRATION_FLOW.md](../../INTEGRATION_FLOW.md). Team 09 and Team
10 integration is managed by Core Team member **[Name / GitHub Handle]**.

Each source folder may contain raw exports from that institution's operational
systems. Loaders discover folders and use their codes as natural keys; teams
select the domain files they own, stage raw values, clean them, and build their
star schema.

---

## 1. Table Inventory in Each University Folder

The following is the current 24-file domain catalog. A source drop may contain
only the datasets supplied for that batch; it is not required to contain all
24 files. Missing optional/domain files are not a university-count or DDL
constraint.

| # | File Name | Topic / Team Owner | Description & Operational Columns |
| :--- | :--- | :--- | :--- |
| 1 | `applicants.csv` | Team 01 (Admissions) | `applicant_id, name, gender, dob, home_city, home_province, home_area_type, program_code, entry_test_marks, admission_date` |
| 2 | `admission_status.csv` | Team 01 (Admissions) | `applicant_id, status, merit_no` |
| 3 | `programs.csv` | Team 02 (Programs) | `program_code, program_name, department, school_name, degree_level, duration_years, total_credit_hours` |
| 4 | `university_programs.csv` | Team 02 (Programs) | `program_code, year, seats, enrolled_count, courses_offered` |
| 5 | `faculty.csv` | Team 03 (Faculty) | `faculty_id, name, gender, highest_degree, designation, department, joining_date, current_salary` |
| 6 | `faculty_yearly.csv` | Team 03 (Faculty) | `faculty_year_id, faculty_id, year, salary_pkr, courses_taught, years_experience` |
| 7 | `course_sections.csv` | Team 04 (Courses) | `section_id, course_code, course_name, program_code, credit_hours, course_type, semester_level, faculty_id, semester` |
| 8 | `enrollments.csv` | Team 04 (Courses) | `enrollment_id, student_id, section_id, attendance_percent, enroll_date` |
| 9 | `exam_marks.csv` | Team 05 (Exams) | `result_id, student_id, course_code, semester, exam_date, midterm, final, assignment` |
| 10 | `grade_scale.csv` | Team 05 (Exams) | `grade_code, min_marks, max_marks, grade_points, result_status` |
| 11 | `fee_types.csv` | Team 06 (Fees) | `fee_type_id, fee_type_name, fee_category, is_refundable_flag` |
| 12 | `fee_challans.csv` | Team 06 (Fees) | `challan_no, student_id, fee_type_id, amount_due, due_date, semester` |
| 13 | `bank_payments.csv` | Team 06 (Fees) | `payment_id, challan_no, amount_paid, payment_date, bank` |
| 14 | `scholarship_programs.csv` | Team 07 (Scholarships) | `scholarship_id, scholarship_name, scholarship_type, funder, max_amount_pkr` |
| 15 | `scholarship_awards.csv` | Team 07 (Scholarships) | `award_id, student_id, scholarship_id, amount_awarded, award_date, status` |
| 16 | `journals.csv` | Team 08 (Research) | `journal_id, journal_name, publisher, country, quartile` |
| 17 | `publications.csv` | Team 08 (Research) | `paper_id, journal_id, publication_date, paper_title, citations, impact_factor, author_count` |
| 18 | `paper_authors.csv` | Team 08 (Research) | `paper_id, faculty_id, author_order` |
| 19 | `facility_types.csv` | Team 09 (Campus & Hostels) | `facility_type_id, facility_type_name, facility_group, unit_name` |
| 20 | `facilities.csv` | Team 09 (Campus & Hostels) | `snapshot_id, facility_type_id, year, units_available, capacity, occupied` |
| 21 | `hostel_occupancy.csv` | Team 09 (Campus & Hostels) | `year, hostel_name, rooms, capacity, students_living` |
| 22 | `employers.csv` | Team 10 (Alumni & Jobs) | `employer_id, employer_name, industry, city, employer_size` |
| 23 | `graduates.csv` | Team 10 (Alumni & Jobs) | `student_id, graduation_year, final_cgpa` |
| 24 | `employment_survey.csv` | Team 10 (Alumni & Jobs) | `placement_id, student_id, employer_id, job_start_date, start_salary, months_to_job, status` |

---

## 2. Intentional Dirty Data Profiles (For ETL Tasks)

The operational data contains real-world defects that teams must clean in `02_clean/`:
1. **Case & Space Anomalies**: Mixed casing (`muhammad ALI`, `FATIMA zahra`), leading/trailing spaces (`" bilal ahmed "`).
2. **Unstandardized Genders**: Multi-variant values (`m`, `f`, `Male`, `Female`, `MALE`, `FEMALE`, `female `, `Male `).
3. **Multiple Date Formats**: `DD/MM/YYYY`, `YYYY-MM-DD`, and `DD-Mon-YYYY`.
4. **Text / Formatted Numerics**: Salaries and fee amounts stored with commas or currency strings (`"180,000"`, `"PKR 250,000"`).
5. **City Spellings**: Slang/abbreviations (`hyd`, `KHI`, `pindi`, `SKR`, `PEW`, `FSD`, `lhr`, `isb`).
6. **Out-of-Range Measures**: Attendance percentages exceeding 100 or containing `%` signs, midterm exam scores > 30.
7. **Missing Data**: Absent exam finals (blank values), missing designations, challans with no matching payments (unpaid/pending fees).
8. **Inconsistent Degree Names**: `PhD`, `Ph.D`, `phd`, `MPhil`, `M.Phil`, `MS`.
9. **Duplicate Records**: Intentional duplicates simulating retry attempts in operational systems.

---

## 3. Team Workflow (How Each Team Uses This Data)

1. **Pick Data**: Team members browse the discovered source folders and select
   the files for their topic.
   - Example: Team 07 selects `scholarship_awards.csv` and
     `scholarship_programs.csv` from each available source folder.
2. **Stage**: Load through the core Python loader into shared PostgreSQL
   `staging`. Team-local `tNN_stg` names in historical materials are not the
   current integrated contract.
3. **Clean (`02_clean`)**: Write SQL cleaning scripts to fix casing, parse dates, cast numeric amounts, and remove duplicates.
4. **Model (`03_model`)**: Build target dimension and fact tables according to the Data Model Catalog.
5. **Test (`04_tests`)**: Run validation queries ensuring zero orphan keys and valid measurement ranges.
