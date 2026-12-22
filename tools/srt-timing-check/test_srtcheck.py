# SPDX-License-Identifier: GPL-3.0-only
import unittest
from srtcheck import check

def cue(n, start='00:00:00,000', end='00:00:02,000'):
    return f'{n}\n{start} --> {end}\nA lighthouse appears.'

class CheckTests(unittest.TestCase):
    def test_bom_crlf(self):
        self.assertEqual(check('\ufeff'+cue(1).replace('\n', '\r\n')), [])
    def test_number(self):
        self.assertIn('consecutive', check(cue(3))[0].message)
    def test_bad_number(self):
        self.assertIn('invalid cue number', check(cue('x'))[0].message)
    def test_clock_ranges(self):
        self.assertTrue(check(cue(1, '00:60:00,000')))
    def test_separator(self):
        self.assertTrue(check(cue(1, '00:00:00.000')))
    def test_same_time(self):
        self.assertIn('later', check(cue(1, end='00:00:00,000'))[0].message)
    def test_reverse(self):
        self.assertIn('later', check(cue(1, start='00:00:03,000'))[0].message)
    def test_overlap(self):
        self.assertEqual([i.level for i in check(cue(1)+'\n\n'+cue(2,'00:00:01,000'))], ['warning'])
    def test_touching(self):
        self.assertEqual(check(cue(1)+'\n \n'+cue(2,'00:00:02,000','00:00:03,000')), [])
    def test_nested_out_of_order(self):
        result=check(cue(1,'00:00:01,000','00:00:02,000')+'\n\n'+cue(2,end='00:00:08,000')+'\n\n'+cue(3,'00:00:05,000','00:00:06,000'))
        self.assertEqual([x.cue for x in result],[1,3])
    def test_empty(self):
        self.assertTrue(check(''))
    def test_no_text(self):
        self.assertIn('missing', check(cue(1).rsplit('\n',1)[0])[0].message)
