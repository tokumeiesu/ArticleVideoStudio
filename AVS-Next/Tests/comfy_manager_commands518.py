"""Real subprocess-style metadata calls, no external pip or Git process."""
import json,os,subprocess,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_manager_commands518 as c

class Commands(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name).resolve();self.site=self.root/'site';self.site.mkdir()
  self.make('demo','1.2','Requires-Dist: leaf>=2\nProvides-Extra: image\nRequires-Dist: pix; extra == "image"\n');self.make('leaf','2.0');self.restore=c.install_manager518(self.root,[self.site]);self.addCleanup(self.restore)
 def make(self,name,version,extra=''):
  p=self.site/f'{name}-{version}.dist-info';p.mkdir();(p/'METADATA').write_text(f'Name: {name}\nVersion: {version}\n{extra}')
 def call(self,*args,**kw):return subprocess.run([sys.executable,'-m','pip',*args],cwd=self.root,capture_output=True,text=True,**kw)
 def test_json_list(self):
  r=self.call('list','--format=json',check=True);self.assertEqual(json.loads(r.stdout),[{'name':'demo','version':'1.2'},{'name':'leaf','version':'2.0'}]);self.assertEqual(r.stderr,'')
 def test_freeze_and_columns(self):
  self.assertEqual(self.call('freeze').stdout,'demo==1.2\nleaf==2.0\n');self.assertIn('demo 1.2',self.call('list').stdout)
 def test_show(self):
  self.assertIn('Version: 1.2',self.call('show','demo').stdout);self.assertEqual(self.call('show','missing').returncode,1)
 def test_install_already_satisfied(self):
  before=sorted(str(x) for x in self.root.rglob('*'));r=self.call('install','demo>=1');self.assertEqual(r.returncode,0);self.assertIn('no installation performed',r.stdout);self.assertEqual(before,sorted(str(x) for x in self.root.rglob('*')))
 def test_install_missing_extra_or_version(self):
  for arg in ('demo[image]','demo>=9','absent'):
   r=self.call('install',arg);self.assertNotEqual(r.returncode,0);self.assertIn('unresolved dependencies',r.stderr)
 def test_check_recursive(self):
  self.assertEqual(self.call('check').returncode,0);(self.site/'leaf-2.0.dist-info/METADATA').write_text('Name: leaf\nVersion: 1.0\n');self.assertNotEqual(self.call('check').returncode,0);self.assertNotEqual(self.call('install','demo').returncode,0)
 def test_requirements_file(self):
  p=self.root/'requirements.txt';p.write_text('# comment\ndemo==1.2 # fixed\n');self.assertEqual(self.call('install','-r',p).returncode,0)
  p.write_text('-r other.txt\n');self.assertNotEqual(self.call('install','-r',p).returncode,0)
 def test_outside_and_link(self):
  with tempfile.TemporaryDirectory() as outside:
   p=Path(outside)/'requirements.txt';p.write_text('demo');link=self.root/'link.txt';link.symlink_to(p)
   for file in (p,link):self.assertNotEqual(self.call('install','-r',file).returncode,0)
 def test_mutation_rejected(self):
  for args in (('install','--upgrade','demo'),('uninstall','demo'),('install','demo @ https://example.org/demo.whl'),('install','--index-url','https://example.org','demo'),('--version',)):
   self.assertNotEqual(self.call(*args).returncode,0)
 def test_popen_io_and_git(self):
  with subprocess.Popen([sys.executable,'-m','pip','list','--format=json'],cwd=self.root,stdout=subprocess.PIPE,stderr=subprocess.STDOUT) as p:
   self.assertEqual(len(json.loads(p.stdout.read())),2);self.assertEqual(p.wait(),0)
  r=subprocess.run(['git','clone','https://github.com/example/repo'],cwd=self.root,capture_output=True,text=True);self.assertNotEqual(r.returncode,0);self.assertIn('fixed-commit',r.stderr)
  with self.assertRaises(subprocess.CalledProcessError):subprocess.check_output([sys.executable,'-m','pip','install','absent'],cwd=self.root,stderr=subprocess.STDOUT)
 def test_scope_and_restore(self):
  with self.assertRaises(ValueError):subprocess.run([sys.executable,'-m','pip','list'],cwd=self.root.parent)
  with self.assertRaises(ValueError):subprocess.run([sys.executable,'-m','pip','list'],cwd=self.root,shell=True)
  self.restore();self.assertEqual(subprocess.check_output([sys.executable,'-c','print(123)']).strip(),b'123')
if __name__=='__main__':unittest.main(verbosity=2)
