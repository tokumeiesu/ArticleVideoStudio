"""Independent policy reference and source wiring checks, not Dart/GPU inference."""
from pathlib import Path
import itertools,json,unittest
R=Path(__file__).resolve().parents[1]
def decision(raw,allow):
    x=json.loads(raw)
    if not isinstance(x,dict) or set(x)!= {'decision','reason','plan'} or not isinstance(x['reason'],str) or not 1<=len(x['reason'].strip())<=400: raise ValueError()
    if x['decision'] in ('keep','stop') and x['plan'] is None:return x['decision']
    if x['decision']=='revise' and allow and isinstance(x['plan'],dict):return 'revise'
    raise ValueError()
def simulated(first,final,preview_ok,render_ok,unchanged):
    if not unchanged:return False,0
    if first=='keep':return True,0
    if first!='revise':return False,0
    return preview_ok and render_ok and final=='keep',1
class Refine447(unittest.TestCase):
 def test_strict_decisions(self):
    for d,plan,allow in itertools.product(['keep','stop','revise','other'],[None,{},[],1],[True,False]):
      raw=json.dumps({'decision':d,'reason':'理由','plan':plan})
      ok=(d in ('keep','stop') and plan is None) or (d=='revise' and allow and isinstance(plan,dict))
      if ok:self.assertEqual(decision(raw,allow),d)
      else:
       with self.assertRaises(ValueError):decision(raw,allow)
 def test_gate(self):
    for first,final,p,r,u in itertools.product(['keep','stop','revise','invalid'],['keep','stop','revise','invalid'],[True,False],[True,False],[True,False]):
      allowed,count=simulated(first,final,p,r,u);self.assertLessEqual(count,1)
      self.assertEqual(allowed,u and (first=='keep' or first=='revise' and p and r and final=='keep'))
 def test_wiring(self):
    ai=(R/'Flutter/lib/ai_production.dart').read_text();f=ai.split('Future<void> refineVideo447',1)[1].split('void clearVideo435',1)[0]
    self.assertEqual(f.count('await _complete('),2);self.assertIn('allowRevision:false',f);self.assertIn('parseVideoAgent436',f);self.assertIn('preview(candidate);check()',f);self.assertIn('sampleReview446(acquire(candidate),check',f);self.assertLess(f.index('final finalDecision='),f.index('videoPlan435=candidate'));self.assertIn("if(finalDecision.decision=='keep')approvedPlan447=candidate",f)
    ui=(R/'Flutter/lib/ai_docks.dart').read_text();self.assertIn('refineAfterReview447=false',ui);self.assertIn('await refinePlan447(plan',ui);self.assertIn('approved!=null',ui);self.assertIn('validPlan(DockServices.of(context),approved)',ui);self.assertIn('allowAudio==audioPermission',ui)
if __name__=='__main__':unittest.main()
