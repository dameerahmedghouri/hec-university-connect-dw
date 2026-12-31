# Model and QA notes

> Historical Team 10 sample and local QA report. SQLite/GoogleSQL adaptation
> results below are not Neon execution evidence. Team 10 integration is managed
> by Core Team member **[Name / GitHub Handle]** on canonical branch
> `origin/team-10`; the extra alumni-employment branch is deprecated. See the
> [master integration flow](../../../INTEGRATION_FLOW.md).

> The cohort, university, and row figures below are historical sample-run
> results only. They are not hardcoded runtime or test expectations.

## Data profile

Each university contributes 491 raw rows. The five employer files match exactly. The 55 catalog rows resolve to 10 hiring companies plus E000. Of 1,200 surveys, 340 say Job, 317 Employed, 310 employed, 117 Not Employed and 116 Unemployed. There are 486 PKR-formatted salaries. Of 967 job dates, 321 are ISO, 322 day/month/year and 324 day-month abbreviation-year. The remaining 233 use 1900-01-01.

## Keys and measures

- t10_stg holds the original fields as strings plus uni_code from the directory. clean_graduates holds graduation_year and final_cgpa. clean_survey keeps parsed source measures for validation and nullable job measures for reporting.
- dim_employer uses employer_id as its unique key. Name, industry, city and size describe the employer. E000 preserves the no-job relationship and has no industry, city or size.
- fact_alumni_placement has one placement_id per surveyed graduate, including non-placements. Student ID and uni_code link to clean_graduates. The branch does not load a shared student dimension. Preserve the original student ID for integration and validate it against the core student dimension before publication. Graduation year comes from graduates.csv, never from the ID. No full graduation date is provided.
- job_start_date is the parsed date or NULL. date_key is YYYYMMDD or 19000101 when there is no job. is_employed is 1 or 0. Salary in PKR and months_to_job are NULL for the 233 not employed. Months use the supplied survey value. Salary frequency is unspecified.
- v_alumni_outcomes groups by campus and graduation year. v_employer_hires adds employer and excludes E000. For combined rates divide total employed by all graduates. Weight salary and time averages by employed count.
- SQL checks enforce logical keys. Identical normalized rows collapse, conflicting keys fail. The fixed row counts protect this particular release.

## Local acceptance results

| University | Graduates | Employed | Rate | Mean starting PKR |
|---|---:|---:|---:|---:|
| NED | 240 | 198 | 82.50% | 147,160 |
| QAU | 240 | 196 | 81.67% | 141,076 |
| KU | 240 | 194 | 80.83% | 140,299 |
| MUET | 240 | 193 | 80.42% | 143,663 |
| NUST | 240 | 186 | 77.50% | 142,614 |
| Total | 1,200 | 967 | 80.58% | 142,978 |

Salary control sum is PKR 138,259,791. Mean reported time is 5.48 months. All 6 cleaning and 10 model assertions passed in SQLite. Four Python tests passed, including corrupted dates, malformed pay, unknown status, employer conflicts, invalid CGPA, negative months and a duplicate ID. GoogleSQL execution and review by the team are separate steps.
