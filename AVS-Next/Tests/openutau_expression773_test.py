"""Run with the pinned real .NET host checkout described in the 00.773 notes."""
from pathlib import Path
import json,sys,unittest
ROOT=Path(__file__).resolve().parents[1]

class ExpressionWiring(unittest.TestCase):
 def test_same_gui_routes_the_real_edited_note(self):
    dart=(ROOT/'Flutter/lib/mobile_openutau312.dart').read_text(encoding='utf8')
    self.assertIn('=>mobileOpenUtauPlan807(score);',dart)
    dart=(ROOT/'Flutter/lib/vocal_openutau587.dart').read_text(encoding='utf8')
    self.assertIn("'Expression':expression",dart)
    self.assertIn("n.intensity,n.expression600",dart)
    self.assertNotIn("provider=='OpenUtau'&&mobileOpenUtauAvailable&&notes.any((n)=>expressionFor600",(ROOT/'Flutter/lib/daw_runtime.dart').read_text(encoding='utf8'))
 def test_ios_and_android_use_the_same_renderer(self):
    matches=list((ROOT/'Adapters').rglob('AvsMobileJob311.cs'))
    self.assertEqual(len(matches),1)
    self.assertIn('AvsMobileScore311.CoreScore',matches[0].read_text(encoding='utf8'))
    for os,path in [('Android','Prepare-OpenUtauMobile-E10d2g.py'),('iOS','Prepare-OpenUtauIos384.py')]:
       self.assertIn('AvsMobileJob311.cs',(ROOT/'Adapters'/os/'BuildSupport'/path).read_text(encoding='utf8'))

if __name__=='__main__':unittest.main(verbosity=2)