import unittest
import sys
from collections import Counter
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from run import build, read, parse

class AlumniTests(unittest.TestCase):
    def test_dates(self):
        for fmt,raw in [('%d/%m/%Y','05/07/2024'),('%d-%b-%Y','05-Jul-2024'),('%Y-%m-%d','2024-07-05')]:
            self.assertEqual(parse(fmt,raw),'2024-07-05')

    def test_bad_rows(self):
        for table,col,value,label in [
            ('graduates',3,'4.50','Graduate identifiers'),
            ('employment_survey',4,'31/02/2024','Survey status'),
            ('employment_survey',5,'PKR 12,34','Survey status'),
            ('employment_survey',6,'-1','Survey status'),
            ('employment_survey',7,'Unknown','Survey status'),
            ('employment_survey',3,'E999','Local student'),
            ('employers',2,'Changed name','Dimension key')]:
            with self.subTest(value=value):
                data=read()
                if label == 'Local student':
                    student_counts = Counter(row[2] for row in data[table])
                    record = next(row for row in data[table] if student_counts[row[2]] == 1)
                    record[col] = value
                else:
                    data[table][0][col]=value
                with self.assertRaisesRegex(ValueError,label):
                    build(data)

    def test_duplicate_id(self):
        data=read()
        data['employment_survey'][1][1]=data['employment_survey'][0][1]
        with self.assertRaisesRegex(ValueError,'Unique survey'):
            build(data)

    def test_metrics(self):
        db,checks=build(read())
        self.assertEqual(len(checks),16)
        result=db.execute(
            'SELECT COUNT(start_salary_pkr),COUNT(months_to_job),SUM(is_employed),'
            'COUNT(*) FILTER (WHERE is_employed=1) '
            'FROM dev_fact_alumni_placement'
        ).fetchone()
        self.assertEqual(result[0], result[1])
        self.assertEqual(result[2], result[3])
        expected_hires = db.execute(
            "SELECT SUM(is_employed) FROM dev_fact_alumni_placement"
        ).fetchone()[0]
        actual_hires = db.execute("SELECT SUM(hires) FROM dev_v_employer_hires").fetchone()[0]
        self.assertEqual(actual_hires, expected_hires)

if __name__=='__main__':
    unittest.main()
