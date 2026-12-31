# Team 10 | Roman Urdu demo guide

> **Sample dashboard walkthrough only.** This guide describes a saved local
> snapshot, not a live Neon report or production ETL run. Team 10 integration
> is managed by Core Team member **[Name / GitHub Handle]** on `origin/team-10`;
> `origin/team-10-alumni-employment` is deprecated. See the
> [master integration flow](../../../INTEGRATION_FLOW.md).

Humara sawal hai ke kis university ke kitne graduates ko job mili, starting salary kitni thi aur job milne mein kitne months lage. Ye results repo ke sample data ke hain. In se poori university ki real placement performance prove nahi hoti.

## Presentation ka tarteeb

1. ZIP extract karo. File Explorer mein teams → team-10 → dashboard → index.html kholo.
2. Present aur phir ETL demo dabao. Play har 7 seconds mein agla step dikhata hai. Pause, Next, Back aur Reset se apni speed par demo do.
3. View SQL mein relevant code dikhao. Actual SQL run karne ke liye [README](../README.md) mein Python commands hain.
4. Validation mein Employed · E000 select karo. Ghalti is liye hai ke E000 ka matlab job nahi mili. Original file safe rehti hai.
5. Overview mein kisi available university par click karo. Employment rate
   ko employed graduates / total graduates se samjhao. Reporting year badal
   kar Employers kholo aur selected cohort ke results dekho.

## Suggested task distribution

Team ke actual names confirm hone ke baad har role ke saamne naam add kar lo.

| Role | Kya samjhana hai | File |
|---|---|---|
| Team lead | Sawal introduce karo, members ka kaam joro, numbers aur final submission review karo | [Runner](../run.py) |
| Staging | Discovered source records ko original form mein rakhna | [Staging](../01_staging/01_stg_alumni.sql) |
| Cleaning | Salaries, status aur dates ko ek format mein lana | [Cleaning](../02_clean/02_clean_alumni.sql) |
| Modeling | Student aur employer codes se records jorna | [Dimension](../03_model/03_dim_employer.sql) aur [Fact](../03_model/03_fact_alumni_placement.sql) |
| QA aur dashboard | Wrong values ka demo, 16 checks, employment rate aur salary comparison | [Tests](../04_tests/04_test_alumni.sql) aur [KPIs](../dashboard/05_kpis.sql) |

## Ek record ki kahani

**Source aur staging** — Kisi discovered `employment_survey.csv` record ko dekho.
Staging mein values pehle text hoti hain. File ke folder se institution code
milta hai. Graduation aur survey alag files ho sakte hain, is liye file-row
totals graduates ki tadaad nahi batate.

**Cleaning** — PKR 72,484 se currency label aur comma hatane par 72484 number banta hai. 05/07/2024 ka matlab 5 July 2024 hai. SQL isay 2024-07-05 banati hai. Job, employed aur Employed ka ek label banta hai. Unemployed aur Not Employed ko doosra label milta hai.

**Modeling** — KU-23-00401 student ID se graduation year 2024 aur CGPA 2.72 milta hai. Employer ID E002 se Afiniti milta hai. Dimension company ki details rakhti hai. Fact mein har graduate ka ek survey hai. Code ke zariye do tables jorne ko JOIN kehte hain.

**Testing** — Ek student ki do placements ya missing company code totals ko ghalat kar sakte hain. SQL checks aise records par build rok dete hain. Browser mein sirf example change hota hai.

**Closing** — 967 ÷ 1,200 × 100 = 80.58%. Baqi 233 ko rate ke total mein rakhte hain. Salary aur job milne ka waqt sirf 967 employed graduates se nikalte hain. Warna 0 salary ko real salary samajhne se average ghalat ho jayega.
