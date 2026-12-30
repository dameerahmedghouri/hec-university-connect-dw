"""Refresh the offline dashboard from the repository's own SQL and CSV files."""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from run import bigquery, local, read_sources, scripts


def build():
    raw = read_sources()
    db = local(raw)
    data = {}
    for name, in db.execute("SELECT name FROM sqlite_master WHERE name LIKE 't09_%'"):
        rows = db.execute(f'SELECT * FROM "{name}"')
        data[name[4:]] = [dict(zip([c[0] for c in rows.description], r)) for r in rows]
    db.close()
    data['sql'] = scripts()
    data['all'] = '\n'.join(bigquery(raw)) + '\n'
    out = HERE / 'warehouse.js'
    out.write_text('const D = ' + json.dumps(data, ensure_ascii=True) + ';\n', encoding='utf-8')
    print('Dashboard ready. Open dashboard/index.html.')


if __name__ == '__main__':
    build()
