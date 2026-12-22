"""Offline ABI/index/archive/activation fixtures. No target OS wheel is executed."""
import hashlib,json,pathlib,sys,tempfile,unittest,zipfile,shutil
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
VENDOR=tempfile.TemporaryDirectory();zipfile.ZipFile(ASSETS/'Packaging-E11c-25.0.zip').extractall(VENDOR.name)
sys.path[:0]=[VENDOR.name,str(ASSETS)]
import native_torch as t
from _avs_packaging_e11c.tags import Tag
from contextlib import contextmanager
@contextmanager
def profile(os,machine,tag):
 with patch.object(t.sys,'platform',os),patch.object(t.platform,'machine',return_value=machine),patch.object(t,'sys_tags',return_value=[tag,Tag('py3','none','any')]):yield
class Profiles(unittest.TestCase):
 def test_abi_matrix(self):
  for os,machine,rid in [('linux','x86_64','linux-x64'),('linux','aarch64','linux-arm64'),('win32','AMD64','win-x64'),('darwin','arm64','osx-arm64')]:
   with profile(os,machine,Tag('cp312','cp312','any')):self.assertTrue(t.abi().startswith(rid+'-cp'));self.assertEqual(t.pin('torch'),'2.10.0' if os=='darwin' else '2.10.0+cpu')
  for os,machine in [('win32','ARM64'),('darwin','x86_64'),('ios','arm64'),('linux','s390x')]:
   with profile(os,machine,Tag('cp312','cp312','any')),self.assertRaises(ValueError):t.abi()
 def test_official_index_selection(self):
  specs=[('win32','AMD64','2.10.0+cpu','cp312-cp312-win_amd64'),('linux','aarch64','2.10.0+cpu','cp312-cp312-manylinux_2_28_aarch64'),('darwin','arm64','2.10.0','cp312-none-macosx_11_0_arm64')]
  raw=''.join(f'<a href="https://download.pytorch.org/whl/cpu/torch-{v}-{tag}.whl#sha256={"a"*64}">wheel</a>' for _,_,v,tag in specs).encode()
  for os,machine,v,tag in specs:
   with profile(os,machine,Tag(*tag.split('-'))):
    selected=t.select_torch(raw);self.assertEqual(selected['filename'],f'torch-{v}-{tag}.whl');self.assertEqual(selected['version'],v)
    invalid=dict(selected,url=selected['url'].replace('download.pytorch.org','evil.example'))
    with self.assertRaises(ValueError):t.descriptor(invalid)
 def test_native_suffix(self):
  for os,machine,positive,negative in [('win32','AMD64','torch/lib/torch_cpu.dll','torch/lib/torch_cpu.so'),('linux','aarch64','torch/lib/libtorch.so.2','torch/lib/torch.dll'),('darwin','arm64','torch/lib/libtorch.dylib','torch/lib/torch.dll')]:
   with profile(os,machine,Tag('cp312','cp312','any')):self.assertTrue(t.native_entry(positive));self.assertFalse(t.native_entry(negative))
 def test_portable_path_guard(self):
  for name in ('CON','nul.txt','COM1.log','LPT²','..','foo.','foo ','foo:bar','foo\\bar','aux .txt'):
   self.assertFalse(t.safe_component(name),name)
  for name in ('torch','libtorch_cpu.dll','__init__.py','正常'):self.assertTrue(t.safe_component(name))
 def test_windows_archive(self):
  tag='cp312-cp312-win_amd64';version='2.10.0+cpu';meta=f'torch-{version}.dist-info/'
  def expand(root,extra):
   p=root/'wheel';site=root/'site';site.mkdir();files={meta+'METADATA':f'Name: torch\nVersion: {version}\n',meta+'WHEEL':f'Wheel-Version: 1.0\nTag: {tag}\n',meta+'RECORD':'', 'torch/__init__.py':'',**extra}
   with zipfile.ZipFile(p,'w') as z:
    for k,v in files.items():z.writestr(k,v)
   filename=f'torch-{version}-{tag}.whl';desc=dict(name='torch',version=version,filename=filename,sha256=t.digest(p),url='https://download.pytorch.org/whl/cpu/'+filename)
   t.expand(desc,p,site,set(),[0,0]);return site
  with profile('win32','AMD64',Tag(*tag.split('-'))):
   with tempfile.TemporaryDirectory() as tmp:
    site=expand(pathlib.Path(tmp),{'torch/lib/torch_cpu.dll':'fixture','torch/bin/convert.exe':'ignored'});self.assertTrue((site/'torch/lib/torch_cpu.dll').is_file());self.assertFalse((site/'torch/bin/convert.exe').exists())
   for extra in ({'torch/lib/torch.so':'wrong native'}, {'torch/lib/torch_cpu.dll':'fixture','torch/CON.txt':'unsafe'}, {'torch/lib/torch_cpu.dll':'fixture','torch/lib/bad.exe':'unsafe'}):
    with tempfile.TemporaryDirectory() as tmp,self.assertRaises(ValueError):expand(pathlib.Path(tmp),extra)
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name);self.pending=self.root/'pending286';self.pending.mkdir();(self.pending/'site').mkdir();(self.pending/'site/x').write_text('new');self.token='a'*32;(self.pending/'token').write_text(self.token);self.lock={'fixture':True};(self.pending/'receipt.json').write_text(json.dumps(dict(lock=self.lock,files=t.inventory(self.pending/'site'))));self.old=self.root/'installed';self.old.mkdir();(self.old/'old').write_text('keep')
 def request(self,op,**extra):return dict(op=op,approved=True,pending=self.token,lock=self.lock,**extra)
 def test_probe_then_commit(self):
  result={'ok':True,'tensor':{'passed':True,'pytorch_verified':True},'selected_image_probe':True};commit=self.request('torch_commit_pending');probe=self.request('torch_probe_pending')
  with patch.object(t,'lock_check'),patch.object(t,'execute',return_value=result) as run:
   with self.assertRaises(ValueError):t.pending_operation(commit,self.root,self.lock)
   self.assertTrue((self.old/'old').exists());self.assertFalse(t.pending_operation(probe,self.root,self.lock)['installed']);self.assertTrue((self.old/'old').exists());run.assert_called_once()
   self.assertTrue(t.pending_operation(commit,self.root,self.lock)['installed']);self.assertEqual((self.old/'site/x').read_text(),'new');self.assertFalse(self.pending.exists());run.assert_called_once()
 def test_bad_probe_and_tamper(self):
  with patch.object(t,'lock_check'),patch.object(t,'execute',return_value={'tensor':{'passed':False}}):
   with self.assertRaises(ValueError):t.pending_operation(self.request('torch_probe_pending'),self.root,self.lock)
   self.assertFalse((self.pending/'probe.json').exists());self.assertTrue((self.old/'old').exists())
  with patch.object(t,'lock_check'),patch.object(t,'execute',return_value={'tensor':{'passed':True,'pytorch_verified':True},'selected_image_probe':True}):
   t.pending_operation(self.request('torch_probe_pending'),self.root,self.lock);(self.pending/'site/x').write_text('altered')
   with self.assertRaises(ValueError):t.pending_operation(self.request('torch_commit_pending'),self.root,self.lock)
   self.assertTrue((self.old/'old').exists())
 def test_interrupted_rename_restores_old(self):
  backup=self.root/'previous286';self.old.rename(backup);t.recover_activation(self.root);self.assertTrue((self.old/'old').is_file());self.assertFalse(backup.exists())
 def test_recovery_after_publication(self):
  backup=self.root/'previous286';self.old.rename(backup);self.pending.rename(self.old)
  with patch.object(t,'lock_check'):t.recover_activation(self.root)
  self.assertFalse(backup.exists());self.assertEqual((self.old/'site/x').read_text(),'new')
 def test_wrong_token(self):
  with patch.object(t,'lock_check'),patch.object(t,'execute') as run:
   req=self.request('torch_probe_pending');req['pending']='b'*32
   with self.assertRaises(ValueError):t.pending_operation(req,self.root,self.lock)
   run.assert_not_called()
 def test_source_wiring(self):
  d=(ROOT/'Flutter/lib/environment_embedded_python.dart').read_text();self.assertIn("'linux-x64','linux-arm64','win-x64','osx-arm64'",d);self.assertIn("'op':'torch_probe_pending'",d);self.assertIn("'op':'torch_commit_pending'",d);self.assertIn("runExclusiveSetup('内蔵Python推論・実行'",d);self.assertIn('check();if(probe',d)
  legacy=ROOT.parent/'Source/Common'
  if legacy.exists():
   for n in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py'):self.assertEqual((ASSETS/n).read_bytes().split(b'\n\n# Next298:',1)[0] if n=='avs_graph_e11c4c.py' else (ASSETS/n).read_bytes(),(legacy/n).read_bytes())
if __name__=='__main__':unittest.main(verbosity=2)
