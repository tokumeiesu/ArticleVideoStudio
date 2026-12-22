"""Registry mixed dependency closure, real ARM64 ELF staging, no device emulation."""
import importlib.util,io,json,shutil,subprocess,sys,unittest,zipfile,shlex,time,urllib.request
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_mobile493 as m,comfy_native495 as c,comfy_backend507 as b

def load(name):
 spec=importlib.util.spec_from_file_location(name+'_514fixture',Path(__file__).with_name(name+'.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
reg=load('comfy_mobile_registry513');native=load('comfy_native494')
class Mixed(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  native.NativeTests.setUpClass();cls.addClassCleanup(native.NativeTests.doClassCleanups)
 def setUp(self):
  self.f=reg.Combined();self.f.setUp();self.addCleanup(self.f.doCleanups)
  self.req=dict(self.f.req);self.req['catalog']=dict(self.req['catalog']);self.req['releases']=dict(self.req['releases']);self.stage=self.f.f.candidate/'.native-download-test';self.stage.mkdir();self.req['stage']=self.stage.name
  for p in self.f.f.stage.glob('*.whl'):shutil.copy2(p,self.stage/p.name)
  self.target=patch.object(c,'target494',return_value=native.ANDROID);self.target.start();self.addCleanup(self.target.stop)
  self.f.stage_node('2.0.0','addon>=2');self.add('addon','2.0',['leaf<2']);self.req['catalog']['addon']=['2.0','1.0']
 def add(self,name,v,deps=(),tag='cp314-cp314-android_26_arm64_v8a',binary=None):
  fn=f'{name}-{v}-{tag}.whl';p=self.stage/fn;dist=f'{name}-{v}.dist-info/'
  with zipfile.ZipFile(p,'w') as z:
   z.writestr(name+'/__init__.py','VALUE=514\n');z.writestr(name+'/native.so',native.NativeTests.elf if binary is None else binary)
   z.writestr(dist+'METADATA',f'Name: {name}\nVersion: {v}\nRequires-Python: >=3\n'+''.join('Requires-Dist: '+x+'\n' for x in deps));z.writestr(dist+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: false\nTag: {tag}\n')
  f=dict(filename=fn,size=p.stat().st_size,digests={'sha256':c.digest(p)},url='https://files.pythonhosted.org/packages/test/'+fn,packagetype='bdist_wheel',yanked=False,requires_python='>=3')
  x=c.metadata495(dict(self.req,name=name,version=v,raw=json.dumps(dict(info=dict(name=name,version=v,requires_dist=list(deps),requires_python='>=3'),urls=[f]))))['release']
  if x['wheel']:self.req['releases'][name+'=='+v]=x;self.req['catalog'][name]=[v]
  return p
 def apply(self):
  d=c.plan495(self.req);self.assertEqual(d['state'],'draft',d);return c.stage495(dict(self.req,id=d['id'],plan=d['plan']))
 def approval(self,row):return dict(self.req,pure_id=None,registry_sha513=row['registry_sha513'],closure_id514=row['id'],closure_receipt514=row['closure_receipt514'])
 def test_mixed_without_prior_pure_and_actual_snapshot(self):
  row=self.apply();self.assertTrue(row['registry_native514']);self.assertEqual(row['packages'],3);self.assertEqual(row['blockers'],[]);self.assertEqual(row['issues'],[]);self.assertEqual(c.status495(self.req),row)
  self.assertFalse((self.f.f.candidate/'mobile-registry-dependencies513'/'ready.json').exists());self.assertNotIn('addon',sys.modules)
  with patch.object(b,'bundled_sites492',return_value=[self.f.f.site]):
   _,_,sites,_,site,issues=b.inputs507(self.approval(row));self.assertEqual(issues,[]);self.assertIn(site,sites)
  self.assertEqual((site/'addon/native.so').read_bytes(),native.NativeTests.elf)
  out=self.f.base/'snapshot';out.mkdir();copy=b.snapshot_dependencies514(self.approval(row),site,out);self.assertEqual(c.inventory(copy),c.inventory(site))
  # Python code actually imports from the exact snapshot in a separate host process.
  # ARM64 shared object is intentionally NOT loaded on x86_64.
  result=subprocess.check_output([sys.executable,'-B','-c','import sys;sys.path.insert(0,sys.argv[1]);import addon;print(addon.VALUE)',str(copy)],text=True);self.assertEqual(result.strip(),'514')
 def test_backtracking_pure_with_native_constraints(self):
  p,_=self.f.f.make('leaf','2.0');shutil.copy2(p,self.stage/p.name);self.req['releases'].update(self.f.f.req['releases']);self.req['catalog']['leaf']=['2.0','1.0']
  row=self.apply();self.assertEqual(next(x['wheel']['version'] for x in row['rows'] if x['name']=='leaf'),'1.0')
 def test_changed_node_invalidates_closure(self):
  row=self.apply();self.f.stage_node('3.0.0','addon>=2');self.assertIsNone(c.status495(self.req)['id'])
  with self.assertRaisesRegex(ValueError,'changed'):b.registry_closure514(self.approval(row))
 def test_receipt_and_tree_tamper(self):
  row=self.apply();req=self.approval(row);site,_=b.registry_closure514(req)
  with self.assertRaisesRegex(ValueError,'changed'):b.registry_closure514(dict(req,closure_receipt514='0'*64))
  (site/'addon/native.so').write_bytes(b'wrong')
  with self.assertRaisesRegex(ValueError,'altered'):b.registry_closure514(req)
 def test_no_double_pure_and_closure(self):
  row=self.apply()
  with self.assertRaisesRegex(ValueError,'replace pure'):b.registry_closure514(dict(self.approval(row),pure_id='1'*64))
 def test_failed_stage_preserves_candidate(self):
  row=self.apply();p=self.stage/'addon-2.0-cp314-cp314-android_26_arm64_v8a.whl';p.write_bytes(b'corrupt')
  with self.assertRaisesRegex(ValueError,'hash/size'):self.apply()
  self.assertEqual(c.status495(self.req),row)
 def test_blocker_refuses_session(self):
  self.req['catalog']['addon']=[];row=self.apply();self.assertTrue(row['blockers'])
  with self.assertRaisesRegex(ValueError,'unresolved'):b.registry_closure514(self.approval(row))
 def test_ios_lock_and_no_execution(self):
  with patch.object(c,'target494',return_value=native.IOS):
   self.add('addon','2.0',tag='cp315-cp315-ios_16_0_arm64_iphoneos',binary=b'not loaded');row=self.apply();lock=row['ios_lock'];self.assertEqual(lock['wheels'][0]['name'],'addon');self.assertEqual(lock['closure_id'],row['id']);self.assertFalse(row['executed']);self.assertTrue(row['issues'])
   with self.assertRaisesRegex(ValueError,'signed iOS'):b.registry_closure514(self.approval(row))
 def combined_source(self):
  src=self.f.combined_source();marker=(A/'comfy_model_store509.py').read_text();return src.replace(marker,'\n'.join((A/n).read_text() for n in ('comfy_native494.py','comfy_native495.py'))+'\n'+marker,1)
 def test_combined_source_and_dispatch(self):
  src=self.combined_source()
  self.assertGreater(len(src.encode()),128000);self.assertLess(len(src.encode()),200000)
  ns={};exec(compile(src,'bundle514','exec'),ns);ns['target494']=lambda:native.ANDROID;ns['bundled_sites492']=lambda:[self.f.f.site]
  value=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_closure_plan495'))));self.assertTrue(value['ok'],value);self.assertEqual(value['recipe'],c.plan495(self.req))
  row=self.apply();req=self.approval(row);self.assertEqual(ns['registry_closure514'](req)[1],row)
 def test_real_4k_alignment_refused(self):
  clang=shutil.which('clang');src=self.f.base/'test.c';src.write_text('int fixture(void){return 514;}');so=self.f.base/'4k.so'
  subprocess.run([clang,'--target=aarch64-linux-android26','-fuse-ld=lld','-nostdlib','-shared','-fPIC','-Wl,-z,max-page-size=4096',str(src),'-o',str(so)],check=True,capture_output=True)
  self.add('addon','2.0',binary=so.read_bytes());row=self.apply();self.assertTrue(row['link_report']['non16k'])
  with self.assertRaisesRegex(ValueError,'16 KiB'):b.registry_closure514(self.approval(row))
 def test_real_c_bridge_extended_source(self):
  cc=shutil.which('cc');config=shutil.which('python3-config')
  if not cc or not config:self.skipTest('host C embedding SDK unavailable')
  driver=self.f.base/'driver.c';driver.write_text(r"""#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s||fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){char *s=readfile(argv[2]),*r=readfile(argv[3]);if(!s||!r)return 2;char *out=avs_python_compile_graph(argv[1],s,r);if(!out)return 4;puts(out);avs_python_free(out);free(s);free(r);return 0;}
""")
  exe=self.f.base/'host';flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True));subprocess.run([cc,str(A/'bridge.c'),str(driver),'-o',str(exe),*flags],check=True,capture_output=True)
  home=subprocess.check_output([config,'--prefix'],text=True).strip();source=self.f.base/'source.py';source.write_text('import sys\nsys.path.insert(0,'+repr(str(A/'Packaging-E11c-25.0.zip'))+')\n'+self.combined_source()+'\nbundled_sites492=lambda:[Path('+repr(str(self.f.f.site))+')]\ntarget494=lambda:'+repr(native.ANDROID)+'\n')
  self.assertGreater(source.stat().st_size,128000);self.assertLess(source.stat().st_size,200000)
  req=self.f.base/'request.json';req.write_text(json.dumps(dict(self.req,op='mobile_closure_plan495')))
  out=subprocess.run([str(exe),home,str(source),str(req)],capture_output=True,text=True,check=True,timeout=30);v=json.loads(out.stdout);self.assertTrue(v['ok'],v);self.assertEqual(v['recipe'],c.plan495(self.req))
 def test_backend_fixture_mixed_snapshot(self):
  self.f.stage_node('3.0.0','addon>=2',code='from addon import VALUE\nNODE_CLASS_MAPPINGS={"Fixture"+str(VALUE):object}')
  row=self.apply();req=dict(self.approval(row),registry_approved513=True,op='mobile_backend_session508',nonce='b'*32)
  path=self.f.base/'backend';path.mkdir();tree=path/'upstream';tree.mkdir();static=path/'frontend';static.mkdir();data=path/'data';data.mkdir()
  site,_=b.registry_closure514(req);copy=b.snapshot_dependencies514(req,site,path);names=b.snapshot_nodes513(req,data)
  main=reg.session.MAIN.replace('a=p.parse_args()',"p.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()\nfrom pathlib import Path\nimport runpy\nassert a.whitelist_custom_nodes==['demo']\nloaded=runpy.run_path(str(Path(a.base_directory)/'custom_nodes/demo/__init__.py'))['NODE_CLASS_MAPPINGS']").replace("{'EmptyImage':{'input':{}}}","{name:{} for name in loaded}")
  (tree/'main.py').write_text(main)
  code='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/"upstream",p/"frontend",p/"data",["demo"])'
  proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip'),str(copy)]),str(path),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (path/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   v=json.loads((path/'result.json').read_text());self.assertTrue(v['official_backend'],v);self.assertEqual(v['closure_receipt514'],row['closure_receipt514']);self.assertTrue(v['websocket_verified'])
   op=urllib.request.build_opener(urllib.request.ProxyHandler({}));rq=urllib.request.Request('http://127.0.0.1:'+str(v['port'])+'/object_info',headers={'X-AVS-Session':'b'*32})
   with op.open(rq,timeout=5) as res:self.assertEqual(json.load(res),{'Fixture514':{}})
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=10)
   proc.stderr.close()
if __name__=='__main__':unittest.main(verbosity=2)
