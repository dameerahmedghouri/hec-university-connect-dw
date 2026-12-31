"""Team 10 local SQL rehearsal and optional GoogleSQL export. Python 3.10+."""
import argparse
import csv
import json
import math
import re
import sqlite3
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
SOURCE_ROOTS = [
    REPO / 'data' / 'universities',
    *(REPO / 'teams').glob('team-*/data/raw'),
    *(REPO / 'teams').glob('team_*/data/raw'),
]
SCHEMA = {
    'employers': 'employer_id employer_name industry city employer_size',
    'graduates': 'student_id graduation_year final_cgpa',
    'employment_survey': 'placement_id student_id employer_id job_start_date start_salary months_to_job status'
}


def read():
    data = {}
    for table, header in SCHEMA.items():
        data[table] = []
        found_files = []
        for root in SOURCE_ROOTS:
            if not root.is_dir():
                continue
            for source_dir in sorted(path for path in root.iterdir() if path.is_dir()):
                path = source_dir / (table+'.csv')
                if path.is_file():
                    found_files.append((source_dir.name.strip().upper(), path))
        for code, path in found_files:
            with path.open(encoding='utf-8-sig', newline='') as stream:
                rows = csv.reader(stream, strict=True)
                if next(rows) != header.split():
                    raise ValueError(f'Bad header in {path}')
                records = list(rows)
            for row in records:
                if len(row) != len(header.split()):
                    raise ValueError(f'Bad column count in {path}')
                data[table].append([code]+row)
        if not found_files:
            raise FileNotFoundError(f'No {table}.csv files found under configured source roots')
    return data


def scripts():
    rehearsal_scripts = {
        '01_stg_alumni.sql',
        '02_clean_alumni.sql',
        '03_dim_employer.sql',
        '03_fact_alumni_placement.sql',
        '04_test_alumni.sql',
    }
    return [
        path.read_text(encoding='utf-8')
        for path in sorted(ROOT.glob('0*/*.sql'))
        if path.name in rehearsal_scripts
    ]


def google_sql(data):
    ddl, *rest = scripts()
    yield ddl
    for key, rows in data.items():
        yield f'INSERT INTO t10_stg.{key} VALUES\n' + ',\n'.join(
            '('+', '.join(json.dumps(x, ensure_ascii=False) for x in row)+')' for row in rows)+';'
    yield from rest


def parse(fmt, value):
    # BigQuery parses English month names, independent of the Windows locale.
    if '%b' in fmt:
        months = 'jan feb mar apr may jun jul aug sep oct nov dec'.split()
        parts = value.lower().split('-')
        if len(parts)!=3 or parts[1] not in months:
            return None
        parts[1] = str(months.index(parts[1])+1)
        value, fmt = '-'.join(parts), '%d-%m-%Y'
    try:
        return datetime.strptime(value, fmt).date().isoformat()
    except ValueError:
        return None


def number(value, kind):
    try:
        n = int(value) if kind=='INT64' else float(value)
        return n if math.isfinite(n) and -2**63 <= n < 2**63 else None
    except (ValueError, TypeError, OverflowError):
        return None


def adapt(sql):
    sql = re.sub(r'--[^\n]*', '', sql)
    sql = re.sub(r'CREATE SCHEMA[^;]+;', '', sql)
    sql = sql.replace('CREATE OR REPLACE', 'CREATE').replace(' STRING',' TEXT')
    sql = sql.replace(' CASCADE', '')
    sql = sql.replace('t10_dev.', 'dev_').replace('t10_stg.', 'stg_')
    sql = sql.replace('SAFE.PARSE_DATE', 'parse_date')
    return re.sub(r'SAFE_CAST\((.*?) AS (INT64|NUMERIC)\)', r"parse_number(\1,'\2')", sql)


def build(data):
    db = sqlite3.connect(':memory:')
    db.row_factory = sqlite3.Row
    db.create_function('parse_date',2,parse)
    db.create_function('parse_number',2,number)
    db.create_function('format_date',2,lambda fmt,v: v.replace('-','') if v else None)
    db.create_function('concat',2,lambda a,b:a+b)
    db.create_function('regexp_contains',2,lambda v,pat: bool(re.search(pat,v)))
    db.create_function('safe_divide',2,lambda a,b:a/b if b else None)
    checks = []
    for index,script in enumerate(scripts()):
        for stmt in filter(None,map(str.strip,adapt(script).split(';'))):
            if stmt.startswith('ASSERT '):
                expr, label = stmt[7:].rsplit('\nAS ',1)
                if not db.execute('SELECT '+expr).fetchone()[0]:
                    raise ValueError('Failed '+label)
                checks.append(label.strip("'"))
            else:
                db.execute(stmt)
        if index==0:
            for key,rows in data.items():
                marks=','.join('?' for _ in rows[0])
                db.executemany(f'INSERT INTO stg_{key} VALUES ({marks})', rows)
    return db,checks


def refresh(db,checks):
    def rows(sql, params=()):
        return [dict(row) for row in db.execute(sql, params)]
    sample_id = db.execute(
        'SELECT placement_id FROM dev_fact_alumni_placement ORDER BY placement_id LIMIT 1'
    ).fetchone()[0]
    report = dict(checks=checks, sql=scripts(),
                  outcomes=rows('SELECT * FROM dev_v_alumni_outcomes ORDER BY graduation_year,uni_code'),
                  hires=rows('SELECT * FROM dev_v_employer_hires ORDER BY employer_id'),
                  profile=rows('SELECT status, COUNT(*) AS n FROM stg_employment_survey GROUP BY status'),
                  sample=rows('SELECT * FROM stg_employment_survey WHERE placement_id=?', (sample_id,))[0],
                  fact=rows('SELECT * FROM dev_fact_alumni_placement WHERE placement_id=?', (sample_id,))[0])
    (ROOT/'dashboard'/'report.js').write_text('const report = '+json.dumps(report)+';\n',encoding='utf-8')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bigquery',type=Path,help='New file for full SQL including raw inserts')
    args=parser.parse_args()
    data=read()
    db,checks=build(data)
    print(len(checks),'SQL checks passed')
    refresh(db,checks)
    for r in db.execute('SELECT uni_code,SUM(employed),SUM(graduates) FROM dev_v_alumni_outcomes GROUP BY uni_code'):
        print(*r)
    if args.bigquery:
        with args.bigquery.open('x',encoding='utf-8') as f:
            f.write('\n'.join(google_sql(data)))
