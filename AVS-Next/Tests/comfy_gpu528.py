"""Linux CUDA candidate, official worker release and desktop output checks (host fixtures)."""
import sys,tempfile,unittest,json
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import native_torch as t,comfy_gpu527 as g,comfy_backend483 as b
from _avs_packaging_e11c.tags import Tag
class Next528(unittest.TestCase):
 def tearDown(self):t.configure527('default')
 def test_linux_cuda_candidate(self):
  with patch.object(t.sys,'platform','linux'),patch.object(t.platform,'machine',return_value='x86_64'),patch.object(t,'sys_tags',return_value=[Tag('cp313','cp313','manylinux_2_28_x86_64')]):
   t.configure527('cu128');self.assertEqual(t.pin('torch'),'2.10.0+cu128');self.assertEqual(t.pin('nvidia-cudnn-cu12'),'9.10.2.21');self.assertEqual(t.pin('cuda-bindings'),'12.9.4');self.assertGreater(t.package_limit528('nvidia-cudnn-cu12'),128*1024**2)
   html=f'<a href="https://download.pytorch.org/whl/cu128/torch-2.10.0%2Bcu128-cp313-cp313-manylinux_2_28_x86_64.whl#sha256={"a"*64}">wheel</a>'.encode();self.assertEqual(t.select_torch(html)['version'],'2.10.0+cu128')
   t.configure527('default');self.assertNotIn('nvidia-cudnn-cu12',t.PINS);self.assertEqual(t.ROOTS,t.BASE_ROOTS528)
 def test_arm_not_admitted(self):
  with patch.object(t.sys,'platform','linux'),patch.object(t.platform,'machine',return_value='aarch64'),self.assertRaises(ValueError):t.configure527('cu128')
 def test_queue_release_only_after_last_job(self):
  class Queue:
   def __init__(self):self.remaining=2;self.flags={}
   def task_done(self,*a,**k):self.remaining-=1;return 'result'
   def get_tasks_remaining(self):return self.remaining
   def set_flag(self,k,v):self.flags[k]=v
   def get_flags(self):return self.flags
  q=Queue()
  with patch.dict(sys.modules,{'server':SimpleNamespace(PromptServer=SimpleNamespace(instance=SimpleNamespace(prompt_queue=q)))}):
   self.assertTrue(g.idle_release528());self.assertTrue(g.idle_release528());self.assertEqual(q.task_done(),'result');self.assertEqual(q.flags,{});q.task_done(status='error');self.assertEqual(q.flags,{'unload_models':True,'free_memory':True})
 def test_queue_missing_contract(self):
  with patch.dict(sys.modules,{'server':SimpleNamespace()}):self.assertFalse(g.idle_release528())
 def test_desktop_output_history(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp).resolve();(p/'ok.png').write_bytes(b'abc');(p/'failed.png').write_bytes(b'bad');(p/'link.png').symlink_to(p/'ok.png');history={'ok':{'status':{'completed':True,'status_str':'success'},'outputs':{'1':{'images':[{'type':'output','filename':n} for n in ('ok.png','link.png','../x.png')]}}},'bad':{'status':{'completed':False,'status_str':'error'},'outputs':{'1':{'images':[{'type':'output','filename':'failed.png'}]}}}}
   q=SimpleNamespace(get_current_queue=lambda:([],[]),get_history=lambda **_:history);rows=b.desktop_catalog528(q,p)['outputs'];self.assertEqual([r['path'] for r in rows],['ok.png']);self.assertEqual(rows[0]['modified_ms'],(p/'ok.png').stat().st_mtime_ns//1000000)
if __name__=='__main__':unittest.main(verbosity=2)
