"""Real filesystem and loopback tests; no official model inference."""
import hashlib, json, os, sys, tempfile, unittest, subprocess, time, urllib.request
from pathlib import Path
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
from comfy_model_store509 import model_store509,check_model_tree509,shared_model_args509
from comfy_model_transfer509 import transfer509
from comfy_models478 import declarations

class StoreTests(unittest.TestCase):
 def setUp(self):
  d=tempfile.TemporaryDirectory();self.addCleanup(d.cleanup);self.base=Path(d.name)/'ai-runtime';self.base.mkdir();self.root=model_store509(self.base)
  self.payload=b'model-fixture';self.item=dict(directory='models/checkpoints',name='nested/model.safetensors',url='https://huggingface.co/a/b',sha256=hashlib.sha256(self.payload).hexdigest(),size=len(self.payload))
  self.workflow={'models':[self.item]};self.items=declarations(self.workflow);self.stage=Path(tempfile.mkdtemp(prefix='.mobile-model509-',dir=self.root.parent));(self.stage/'payload.part').write_bytes(self.payload)
  self.req=dict(base=str(self.base),workflow=self.workflow,op='model_commit509',approved=True,models=self.items,item=self.items[0],stage=str(self.stage));self.dest=self.root/'checkpoints/nested/model.safetensors'
 def test_plan(self):
  r=transfer509(dict(self.req,op='model_plan509'));self.assertEqual(r['models'][0]['state'],'missing');self.assertFalse(r['executed'])
 def test_publish_and_reuse(self):
  inode=(self.stage/'payload.part').stat().st_ino;r=transfer509(self.req);self.assertEqual(r['model']['state'],'verified');self.assertEqual(self.dest.read_bytes(),self.payload);self.assertEqual(self.dest.stat().st_ino,inode);self.assertFalse((self.stage/'payload.part').exists());self.assertEqual(transfer509(dict(self.req,op='model_plan509'))['models'][0]['state'],'verified')
 def test_no_overwrite(self):
  self.dest.parent.mkdir(parents=True);self.dest.write_bytes(b'old');
  with self.assertRaises(FileExistsError):transfer509(self.req)
  self.assertEqual(self.dest.read_bytes(),b'old')
 def test_hash(self):
  (self.stage/'payload.part').write_bytes(b'x'*len(self.payload))
  with self.assertRaisesRegex(ValueError,'SHA-256'):transfer509(self.req)
  self.assertFalse(self.dest.exists())
 def test_size(self):
  (self.stage/'payload.part').write_bytes(b'x')
  with self.assertRaisesRegex(ValueError,'size'):transfer509(self.req)
 def test_approval(self):
  for changes in [dict(approved=False),dict(models=[]),dict(item=dict(self.items[0],name='other'))]:
   with self.assertRaises(ValueError):transfer509(dict(self.req,**changes))
 def test_stage_outside(self):
  with self.assertRaises(ValueError):transfer509(dict(self.req,stage=str(self.base)))
 def test_link(self):
  (self.root/'checkpoints').symlink_to(self.stage,target_is_directory=True)
  with self.assertRaises(ValueError):transfer509(self.req)
  with self.assertRaises(ValueError):check_model_tree509(self.root)
 def test_payload_link(self):
  (self.stage/'payload.part').unlink();(self.stage/'payload.part').symlink_to('/etc/passwd')
  with self.assertRaises(ValueError):transfer509(self.req)
 def test_special_file(self):
  os.mkfifo(self.root/'pipe')
  with self.assertRaises(ValueError):check_model_tree509(self.root)
 def test_shared_only_persistent(self):
  upstream=self.base/'comfy-upstream-v1';upstream.mkdir();req=dict(root=str(upstream),shared_models509=True,op='mobile_backend_session508')
  self.assertEqual(shared_model_args509(req),['--models-directory',str(self.root)]);self.assertEqual(shared_model_args509(dict(req,op='mobile_backend507')),[]);self.assertEqual(shared_model_args509(dict(req,shared_models509=False)),[])
 def test_no_size_cap_or_copy(self):
  self.dest.parent.mkdir(parents=True);f=self.dest.open('wb');f.truncate(10*1024**3);f.close();self.assertEqual(check_model_tree509(self.root),self.root);self.assertEqual(self.dest.stat().st_size,10*1024**3)
 def test_concatenated_dispatch(self):
  ns={};exec('\n'.join((A/n).read_text() for n in ['comfy_models478.py','comfy_model_store509.py','comfy_model_transfer509.py']),ns);r=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='model_plan509'))));self.assertTrue(r['ok'],r);self.assertEqual(r['recipe']['models'][0]['state'],'missing')
 def test_persistent_server_receives_shared_path(self):
  # Existing real HTTP/WS fixture, extended only to check official CLI argument.
  import importlib.util
  sp=importlib.util.spec_from_file_location('session_fixture',Path(__file__).with_name('comfy_session508.py'));m=importlib.util.module_from_spec(sp);sp.loader.exec_module(m)
  upstream=self.base/'comfy-upstream-v1';upstream.mkdir();self.dest.parent.mkdir(parents=True);self.dest.write_bytes(self.payload)
  session=self.base/'session';session.mkdir()
  for n in ('upstream','frontend','data'):(session/n).mkdir()
  fixture=m.MAIN.replace('a=p.parse_args()',"p.add_argument('--models-directory');a=p.parse_args()\nfrom pathlib import Path\nassert (Path(a.models_directory)/'checkpoints/nested/model.safetensors').read_bytes()==b'model-fixture'\nassert Path(a.base_directory)!=Path(a.models_directory).parent")
  (session/'upstream/main.py').write_text(fixture)
  req=dict(op='mobile_backend_session508',root=str(upstream),shared_models509=True,nonce='a'*32,commit='b'*40,source_sha256='c'*64,wheel_sha256='d'*64,pure_id=None)
  code="import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/'upstream',p/'frontend',p/'data')"
  proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip')]),str(session),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (session/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   r=json.loads((session/'result.json').read_text());self.assertTrue(r['official_backend'],r);self.assertTrue(r['shared_models509']);self.assertFalse(r['model_inference']);self.assertIsNone(proc.poll())
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=10)
   proc.stderr.close()
if __name__=='__main__':unittest.main()
