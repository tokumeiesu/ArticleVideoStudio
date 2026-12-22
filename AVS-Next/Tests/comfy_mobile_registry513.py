"""Combined pure dependencies + explicit approved Android node snapshots.
Network replies and backend are fixtures; real files and Python node import.
"""
import importlib.util,io,json,os,sys,tempfile,unittest,zipfile,subprocess,time,urllib.request,shutil,shlex
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_mobile493 as m,comfy_registry485 as r,comfy_backend507 as b

def load(n):
 spec=importlib.util.spec_from_file_location(n+'_fixture',Path(__file__).with_name(n+'.py'));module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
f=load('comfy_mobile493');session=load('comfy_session508')

class Combined(unittest.TestCase):
 def setUp(self):
  self.f=f.MobileDependencyTests();self.f.setUp();self.addCleanup(self.f.doCleanups)
  self.root=self.f.root;self.req=dict(self.f.req,registry513=True);self.base=self.root.parent
  self.f.make('addon','1.0',deps=['leaf>=1']);self.req['catalog']['addon']=['1.0']
  d=self.f.site/'torch-2.5.dist-info';d.mkdir();(d/'METADATA').write_text('Name: torch\nVersion: 2.5\n')
  self.node=self.stage_node()
 def stage_node(self,ver='1.0.0',requirement='addon>=1',code='NODE_CLASS_MAPPINGS={"FixtureNode":object}'): 
  archive=io.BytesIO()
  with zipfile.ZipFile(archive,'w') as z:z.writestr('__init__.py',code);z.writestr('requirements.txt',requirement+'\n');z.writestr('install.py','raise RuntimeError("never execute installer")')
  with patch.object(r,'fetch',side_effect=lambda url,host,limit,out:out.write(archive.getvalue())):
   return r.store_candidate488(r.pack_dir(r.root_dir(self.base),'demo'),dict(id='demo',version=ver,url='https://cdn.comfy.org/demo.zip',requirements=[]),'cdn.comfy.org')
 def apply(self):
  draft=m.plan493(self.req);return m.stage493(dict(self.req,plan=draft['plan'],id=draft['id']))
 def test_combined_real_staging_and_cache_separation(self):
  prior=self.f.apply();result=self.apply();self.assertEqual(result['packages'],3);self.assertEqual(result['blockers'],[]);self.assertEqual(result['issues'],[]);self.assertFalse(result['executed']);self.assertEqual(m.status493(self.req),result);self.assertEqual(m.status493(self.f.req),prior)
  self.assertNotEqual(result['id'],prior['id']);self.assertTrue((self.f.candidate/'mobile-registry-dependencies513'/result['id']/'site/addon/__init__.py').is_file());self.assertNotIn('addon',sys.modules)
 def test_updated_node_invalidates_approval(self):
  result=self.apply();self.stage_node('2.0.0');self.assertIsNone(m.status493(self.req)['id']);self.assertTrue((self.f.candidate/'mobile-registry-dependencies513'/result['id']).is_dir())
  with self.assertRaisesRegex(ValueError,'changed'):m.context493(dict(self.req,registry_sha513=result['registry_sha513']))
 def test_unsupported_url_and_conflict(self):
  self.stage_node('2.0.0','addon @ https://example.com/addon.whl')
  with self.assertRaisesRegex(ValueError,'URL'):m.plan493(self.req)
  self.stage_node('3.0.0','torch>=99')
  with self.assertRaisesRegex(ValueError,'conflict'):m.plan493(self.req)
 def test_native_blocker_and_backend_refusal(self):
  self.stage_node('2.0.0','notmobile>=1');self.req['catalog']['notmobile']=[];v=self.apply();self.assertTrue(any('notmobile' in x for x in v['blockers']))
  with patch.object(b,'bundled_sites492',return_value=[self.f.site]):
   with self.assertRaisesRegex(ValueError,'unresolved Registry'):b.inputs507(dict(self.req,pure_id=v['id'],registry_sha513=v['registry_sha513']))
 def test_real_snapshot_exact_approval(self):
  result=self.apply();data=self.base/'session';data.mkdir();req=dict(self.req,registry_sha513=result['registry_sha513'],op='mobile_backend_session508')
  with self.assertRaisesRegex(ValueError,'approval'):b.snapshot_nodes513(req,data)
  self.assertFalse((data/'custom_nodes').exists());req['registry_approved513']=True
  self.assertEqual(b.snapshot_nodes513(req,data),['demo']);self.assertTrue((data/'custom_nodes/demo/__init__.py').is_file());self.assertNotIn('demo',sys.modules)
  self.stage_node('2.0.0');other=self.base/'other';other.mkdir()
  with self.assertRaisesRegex(ValueError,'changed'):b.snapshot_nodes513(req,other)
 def test_altered_node_refused(self):
  result=self.apply();p=self.base/'comfy-registry485/node-demo'/('1.0.0-'+self.node['sha256'])/'tree/__init__.py';p.write_text('modified');data=self.base/'session';data.mkdir()
  with self.assertRaisesRegex(ValueError,'changed'):b.snapshot_nodes513(dict(self.req,registry_sha513=result['registry_sha513'],registry_approved513=True,op='mobile_backend_session508'),data)
 def combined_source(self):
  source='\n'.join((A/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py'))+'\nimport types as _avs_types513\n_avs_registry513=_avs_types513.ModuleType("avs_registry513")\n_avs_registry513.__dict__.update(globals())\nexec(compile('+json.dumps((A/'comfy_registry485.py').read_text())+',"avs_registry513","exec"),_avs_registry513.__dict__)\n'+'\n'.join((A/n).read_text() for n in ('comfy_mobile493.py','comfy_model_store509.py','comfy_manager_commands518.py','comfy_gpu527.py','comfy_backend507.py'))
  return source
 def test_concat_and_limit(self):
  source=self.combined_source();self.assertLess(len(source.encode()),200000);self.assertGreater(len(source.encode()),100000);ns={};exec(compile(source,'bundled513','exec'),ns);ns['bundled_sites492']=lambda:[self.f.site]
  response=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_context493'))));self.assertTrue(response['ok'],response);self.assertEqual(response['recipe']['identity']['registry_sha513'],m.stable493(r.candidates(self.base)))
 def test_real_c_bridge_combined_source(self):
  cc=shutil.which('cc');config=shutil.which('python3-config')
  if not cc or not config:self.skipTest('host C embedding SDK unavailable')
  driver=self.base/'driver.c';driver.write_text(r"""#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s||fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){char *s=readfile(argv[2]),*r=readfile(argv[3]);if(!s||!r)return 2;char *out=avs_python_compile_graph(argv[1],s,r);if(!out)return 4;puts(out);avs_python_free(out);free(s);free(r);return 0;}
""")
  exe=self.base/'host';flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True));subprocess.run([cc,str(A/'bridge.c'),str(driver),'-o',str(exe),*flags],check=True,capture_output=True)
  home=subprocess.check_output([config,'--prefix'],text=True).strip()
  source=self.base/'source.py';source.write_text('import sys\nsys.path.insert(0,'+repr(str(A/'Packaging-E11c-25.0.zip'))+')\n'+self.combined_source()+'\nbundled_sites492=lambda:[Path('+repr(str(self.f.site))+')]\n')
  self.assertGreater(source.stat().st_size,100000);self.assertLess(source.stat().st_size,200000)
  req=self.base/'request.json';req.write_text(json.dumps(dict(self.req,op='mobile_context493')))
  out=subprocess.run([str(exe),home,str(source),str(req)],capture_output=True,text=True,check=True,timeout=30)
  v=json.loads(out.stdout);self.assertTrue(v['ok'],v);self.assertEqual(v['recipe']['identity']['registry_sha513'],m.stable493(r.candidates(self.base)))
 def test_real_backend_fixture_imports_approved_node(self):
  # Real approved node snapshot, fixture backend parses upstream whitelist and
  # imports a test node; HTTP /object_info and WebSocket inspected by launcher.
  # Rewrite the fixture's wheel as a genuine importable package and update its
  # fixture index digest. It is still never imported during acquisition/staging.
  wheel=self.f.stage/'addon-1.0-py3-none-any.whl'
  with zipfile.ZipFile(wheel) as z:contents={n:z.read(n) for n in z.namelist()}
  contents['addon/__init__.py']=b'NAME="FixtureNode"\n'
  with zipfile.ZipFile(wheel,'w') as z:
   for n,value in contents.items():z.writestr(n,value)
  row=self.req['releases']['addon==1.0']['wheel'];row.update(size=wheel.stat().st_size,sha256=m.digest(wheel))
  self.stage_node('2.0.0',code='from addon import NAME\nNODE_CLASS_MAPPINGS={NAME:object}')
  result=self.apply();path=self.base/'backend';path.mkdir();tree=path/'upstream';tree.mkdir();static=path/'frontend';static.mkdir();data=path/'data';data.mkdir()
  req=dict(self.req,registry_sha513=result['registry_sha513'],registry_approved513=True,op='mobile_backend_session508',nonce='a'*32,pure_id=result['id'])
  names=b.snapshot_nodes513(req,data)
  main=session.MAIN.replace('a=p.parse_args()',"p.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()\nfrom pathlib import Path\nimport runpy\nassert a.whitelist_custom_nodes==['demo']\nloaded=runpy.run_path(str(Path(a.base_directory)/'custom_nodes/demo/__init__.py'))['NODE_CLASS_MAPPINGS']") .replace("{'EmptyImage':{'input':{}}}","{name:{} for name in loaded}")
  (tree/'main.py').write_text(main)
  code='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/"upstream",p/"frontend",p/"data",["demo"])'
  proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip'),str(self.f.candidate/'mobile-registry-dependencies513'/result['id']/'site')]),str(path),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (path/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   v=json.loads((path/'result.json').read_text());self.assertTrue(v['official_backend'],v);self.assertEqual(v['registry_sha513'],result['registry_sha513']);self.assertEqual(v['nodes'],1)
   op=urllib.request.build_opener(urllib.request.ProxyHandler({}));rq=urllib.request.Request('http://127.0.0.1:'+str(v['port'])+'/object_info',headers={'X-AVS-Session':'a'*32})
   with op.open(rq,timeout=5) as res:self.assertEqual(json.load(res),{'FixtureNode':{}})
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=10)
   proc.stderr.close()

if __name__=='__main__':unittest.main()
