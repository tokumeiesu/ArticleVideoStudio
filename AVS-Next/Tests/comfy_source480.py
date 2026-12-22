import importlib.util, json, hashlib, os, stat, tempfile, unittest, zipfile, shutil, shlex, subprocess, sys
from pathlib import Path
from unittest.mock import patch
BASE=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('source480',BASE/'Flutter/assets/embedded_python/comfy_source480.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class SourceTest(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name)/'comfy-upstream-v1';self.root.mkdir();self.commit='a'*40
 def fixture(self,commit=None,extra=(),main='raise RuntimeError("must not run")\n'):
  commit=commit or self.commit;p=self.root/commit;p.mkdir();prefix='ComfyUI-'+commit+'/'
  with zipfile.ZipFile(p/'source.zip','w',zipfile.ZIP_DEFLATED) as z:
   for n,v in [('main.py',main),('nodes.py','raise RuntimeError("must not import")'),('comfy/model_management.py','pass'),('requirements.txt','comfyui-frontend-package==1.99.0\ntorch\n# comment\nnew-model[extra]>=3; python_version >= "3.12"\n')]:z.writestr(prefix+n,v)
   for n,v in extra:z.writestr(prefix+n if isinstance(n,str) else n,v)
  a=p/'source.zip';(p/'receipt.json').write_text(json.dumps(dict(schema=1,commit=commit,executed=False,sha256=m.digest(a),bytes=a.stat().st_size)));return p
 def test_prepare_reuse_no_execution(self):
  p=self.fixture();r=m.prepare(self.root,self.commit);self.assertEqual(r['files'],4);self.assertEqual(r['frontend'],['comfyui-frontend-package==1.99.0']);self.assertIn('new-model[extra]>=3; python_version >= "3.12"',r['requirements']);self.assertFalse(r['executed']);self.assertFalse(r['runtime_ready']);self.assertTrue(m.prepare(self.root,self.commit)['reused']);self.assertTrue((p/'prepared480/tree/main.py').is_file());self.assertFalse(list(p.glob('.prepare480-*')))
 def test_traversal_rollback(self):
  self.fixture();m.prepare(self.root,self.commit);other='b'*40;p=self.fixture(other,extra=[('../escape.py','pass')]);self.assertRaises(ValueError,m.prepare,self.root,other);self.assertTrue(m.prepare(self.root,self.commit)['reused']);self.assertFalse((p/'prepared480').exists());self.assertFalse(list(p.glob('.prepare480-*')))
 def test_link(self):
  info=zipfile.ZipInfo('ComfyUI-'+self.commit+'/bad');info.create_system=3;info.external_attr=(stat.S_IFLNK|0o777)<<16;p=self.fixture(extra=[(info,'../../outside')]);self.assertRaises(ValueError,m.prepare,self.root,self.commit);self.assertFalse((p/'prepared480').exists())
 def test_case_collision(self):
  self.fixture(extra=[('Comfy/X.py','pass')]);self.assertRaises(ValueError,m.prepare,self.root,self.commit)
 def test_bad_syntax(self):
  p=self.fixture(main='def x(\n');self.assertRaises(SyntaxError,m.prepare,self.root,self.commit);self.assertFalse((p/'prepared480').exists())
 def test_tamper(self):
  p=self.fixture();m.prepare(self.root,self.commit);(p/'prepared480/tree/nodes.py').write_text('pass');self.assertRaises(ValueError,m.prepare,self.root,self.commit)
 def test_archive_tamper(self):
  p=self.fixture();a=p/'source.zip';a.write_bytes(a.read_bytes()+b'x');self.assertRaises(ValueError,m.prepare,self.root,self.commit)
 def test_expansion_limit(self):
  self.fixture();
  with patch.object(m,'MAX_TOTAL',10):self.assertRaises(ValueError,m.prepare,self.root,self.commit)
 def test_bridge(self):
  self.fixture();r=json.loads(m.dispatch(json.dumps(dict(op='comfy_source_prepare480',root=str(self.root),commit=self.commit))));self.assertTrue(r['ok']);self.assertTrue(r['recipe']['syntax_checked'])
 def test_desktop_dispatch(self):
  self.fixture();assets=str(BASE/'Flutter/assets/embedded_python');sys.path.insert(0,str(Path(assets)/'Packaging-E11c-25.0.zip'));sys.path.insert(0,assets);sys.path.insert(0,assets)
  try:
   import dependency_setup
   hostlib=self.root.parent/'private-python-v1'/'installed'/'lib'/'python3.13'
   # Production host puts its private stdlib at sys.path[0].
   sys.path[0]=str(hostlib);r=json.loads(dependency_setup.dispatch(json.dumps({'op':'comfy_source_prepare480','commit':self.commit})))
   self.assertTrue(r['ok'],r);self.assertEqual(r['commit'],self.commit);self.assertFalse(r['runtime_ready'])
  finally:sys.path.pop(0);sys.path.pop(0);sys.path.pop(0)
 @unittest.skipUnless(shutil.which('cc') and shutil.which('python3-config'),'host C compiler/CPython SDK unavailable')
 def test_native_bridge(self):
  self.fixture();d=Path(self.tmp.name);test=d/'bridge_test.c';test.write_text(r'''#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s)return NULL;if(fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){if(argc!=4)return 1;char *s=readfile(argv[2]),*r=readfile(argv[3]);if(!s||!r)return 2;for(int i=0;i<2;i++){char *out=avs_python_compile_graph(argv[1],s,r);if(!out)return 3;puts(out);avs_python_free(out);}free(s);free(r);return 0;}
''');exe=d/'host';config=shutil.which('python3-config');flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True));subprocess.run(['cc',str(BASE/'Flutter/assets/embedded_python/bridge.c'),str(test),'-o',str(exe),*flags],check=True)
  req=d/'request.json';req.write_text(json.dumps(dict(op='comfy_source_prepare480',root=str(self.root),commit=self.commit)))
  home=subprocess.check_output([config,'--prefix'],text=True).strip();r=subprocess.run([str(exe),home,str(BASE/'Flutter/assets/embedded_python/comfy_source480.py'),str(req)],capture_output=True,text=True,check=True)
  results=[json.loads(line) for line in r.stdout.splitlines()];self.assertEqual(len(results),2);self.assertTrue(all(x['ok'] and x['recipe']['executed'] is False for x in results));self.assertFalse(results[0]['recipe']['reused']);self.assertTrue(results[1]['recipe']['reused'])
if __name__=='__main__':unittest.main()
