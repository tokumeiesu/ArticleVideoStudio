"""Metadata, approval, snapshot and real socket bootstrap against a fixture.
No actual official model or upstream main.py is used in this test.
"""
import json,os,subprocess,sys,tempfile,unittest,zipfile,select,urllib.request,urllib.error,asyncio
from pathlib import Path
import importlib.util
spec=importlib.util.spec_from_file_location("frontend_fixture481",Path(__file__).with_name("comfy_frontend481.py"))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
ASSETS=fixture.ASSETS;digest=fixture.digest
import comfy_backend483 as b

class BackendTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name);self.site=self.root/'site';self.site.mkdir()
 def package(self,name,version,deps=(),extras=(),py='>=3.9'):
  p=self.site/(name+'-'+version+'.dist-info');p.mkdir();(p/'METADATA').write_text('\n'.join(['Name: '+name,'Version: '+version,'Requires-Python: '+py,*('Requires-Dist: '+x for x in deps),*('Provides-Extra: '+x for x in extras)])+'\n')
 def test_missing_and_versions(self):
  self.package('torch','2.5.1');self.assertEqual(b.dependency_report(['torch>=2','comfyui-frontend-package==1.0','unused; python_version < "2"'],[self.site],'1.0'),[])
  issues=b.dependency_report(['torch>=3','aiohttp','-r other.txt','pkg @ https://example.com/pkg.whl'],[self.site],'1.0');self.assertEqual(len(issues),4)
 def test_transitive_extras(self):
  self.package('a','1.0',['dep>=2; extra == "audio"'],['audio']);self.package('dep','1.0')
  self.assertEqual(b.dependency_report(['a'],[self.site],'1.0'),[]);self.assertTrue(b.dependency_report(['a[audio]'],[self.site],'1.0')[0].startswith('version mismatch'))
  self.assertTrue(b.dependency_report(['a[other]'],[self.site],'1.0')[0].startswith('missing extra'))
 def test_python_and_duplicate(self):
  self.package('a','1.0',py='<2');self.assertEqual(b.dependency_report(['a'],[self.site],'1.0'),['Python mismatch: a'])
  self.package('a','2.0');self.assertRaises(ValueError,b.dependency_report,['a'],[self.site],'1.0')
 def fixture(self):
  f=fixture.FrontendTests();f.setUp();self.addCleanup(f.doCleanups)
  archive=f.candidate/'source.zip';main='''import argparse,asyncio\nfrom aiohttp import web\np=argparse.ArgumentParser()\np.add_argument('--listen');p.add_argument('--port',type=int);p.add_argument('--disable-auto-launch',action='store_true');p.add_argument('--disable-all-custom-nodes',action='store_true');p.add_argument('--cpu',action='store_true');p.add_argument('--front-end-root');p.add_argument('--base-directory');p.add_argument('--whitelist-custom-nodes',nargs='+');\nfor n in ('models','input','output','temp','user'):p.add_argument('--'+n+'-directory')\na=p.parse_args()\nassert a.disable_auto_launch and a.disable_all_custom_nodes and a.cpu\nasync def main():\n app=web.Application()\n async def info(r):\n  result={'Fixture':{'input':{}}}\n  if a.whitelist_custom_nodes:\n   import importlib.util,sys\n   from pathlib import Path\n   for name in a.whitelist_custom_nodes:\n    path=Path(a.base_directory)/'custom_nodes'/name/'__init__.py';spec=importlib.util.spec_from_file_location(name,path,submodule_search_locations=[str(path.parent)]);mod=importlib.util.module_from_spec(spec);sys.modules[name]=mod;spec.loader.exec_module(mod);result.update({k:{'input':v.INPUT_TYPES()} for k,v in mod.NODE_CLASS_MAPPINGS.items()})\n  return web.json_response(result)\n async def stats(r):return web.json_response({'system':{},'devices':[]})\n async def ws(r):\n  s=web.WebSocketResponse();await s.prepare(r);await s.send_json({'type':'status','data':{}});await s.receive();return s\n app.router.add_get('/object_info',info);app.router.add_get('/system_stats',stats);app.router.add_get('/ws',ws)\n runner=web.AppRunner(app);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()\nasyncio.run(main())\n'''
  with zipfile.ZipFile(archive,'w') as z:
   for name,value in {'main.py':main,'nodes.py':'pass','comfy/model_management.py':'pass','server.py':"from types import SimpleNamespace\nclass Queue:\n def get_current_queue(self):return [],[]\n def get_history(self,max_items):return {'test':{'status':{'completed':True,'status_str':'success'},'outputs':{'1':{'images':[{'filename':'result.png','type':'output'}]}}}}\nPromptServer=SimpleNamespace(instance=SimpleNamespace(prompt_queue=Queue()))\n",'requirements.txt':'comfyui-frontend-package==1.99.0\n'}.items():z.writestr('ComfyUI-'+f.commit+'/'+name,value)
  receipt=f.candidate/'receipt.json';record=json.loads(receipt.read_text());record.update(sha256=digest(archive),bytes=archive.stat().st_size);receipt.write_text(json.dumps(record));wheel=f.wheel();f.install(wheel)
  return f,dict(commit=f.commit,approved=True,source_sha256=record['sha256'],wheel_sha256=digest(wheel),nonce='a'*32)
 def test_approval_and_tamper(self):
  f,req=self.fixture();self.assertEqual(b.approved_assets(f.root,req)[0],f.candidate)
  for changed in (dict(approved=False),dict(source_sha256='b'*64),dict(wheel_sha256='c'*64)):
   self.assertRaises(ValueError,b.approved_assets,f.root,dict(req,**changed))
  (f.candidate/'prepared480/tree/main.py').write_text('tampered');self.assertRaises(ValueError,b.approved_assets,f.root,req)
 def test_bad_nonce_and_heartbeat(self):
  f,req=self.fixture();self.assertRaises(ValueError,b.launch,f.root,self.root,dict(req,nonce='invalid'));self.assertRaises(ValueError,b.launch,f.root,self.root,req)
 def test_real_listener_fixture(self):self._listener_fixture(False)
 def test_native_listener_fixture(self):self._listener_fixture(True)
 def _listener_fixture(self,native):
  try:import aiohttp
  except ImportError:self.skipTest('aiohttp test fixture unavailable')
  f,req=self.fixture();scratch=self.root/'scratch';scratch.mkdir();(scratch/'avs-backend-heartbeat').write_text(req['nonce'])
  if native:
   import shutil,platform
   req['avs_native_rid532']='linux-arm64' if platform.machine() in ('aarch64','arm64') else 'linux-x64'
   dest=scratch/'avs-native532';dest.mkdir();shutil.copy2(ASSETS/'comfy_whisper532.py',dest);shutil.copy2(ASSETS/'comfy_diffusion533.py',dest);shutil.copy2(ASSETS/'comfy_llama534.py',dest);shutil.copy2(ASSETS.parent/'environment/llama_job.py',dest)
  # Fixture injects sites; real product verifies the actual installed PyTorch receipt.
  code='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend483 as b;b.verified_sites=lambda base,scratch:[];b.launch(Path(sys.argv[2]),Path(sys.argv[3]),json.loads(sys.argv[4]))'
  p=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]),str(f.root),str(self.root),json.dumps(req)],cwd=scratch,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
  try:
   self.assertTrue(select.select([p.stdout],[],[],15)[0],'listener did not start');line=p.stdout.readline().strip();self.assertTrue(line.startswith('AVS_COMFY483 '+req['nonce']+' '),line)
   port=int(line.split()[-1]);url=f'http://127.0.0.1:{port}'
   expected={'Fixture':{'input':{}}}
   if native:
    expected['AVSNativeWhisper532']={'input':{'required':{'audio':['AUDIO']}}}
    import runpy
    node=runpy.run_path(str(ASSETS/'comfy_diffusion533.py'))['build_node533'](None,None,None,None,None)
    expected['AVSNativeDiffusion533']={'input':json.loads(json.dumps(node.INPUT_TYPES()))}
    node=runpy.run_path(str(ASSETS/'comfy_llama534.py'))['build_node534'](None,req['avs_native_rid532'],None,None,None)
    expected['AVSNativeLlm534']={'input':json.loads(json.dumps(node.INPUT_TYPES()))}
   self.assertEqual(json.load(urllib.request.urlopen(url+'/object_info',timeout=3)),expected)
   self.assertEqual(json.load(urllib.request.urlopen(url+'/system_stats',timeout=3)),{'system':{},'devices':[]})
   output=self.root/'comfy-models-v1/output/result.png';output.write_bytes(b'fixture')
   with self.assertRaises(urllib.error.HTTPError) as e:urllib.request.urlopen(url+'/avs/outputs510',timeout=3)
   self.assertEqual(e.exception.code,403);e.exception.close()
   request=urllib.request.Request(url+'/avs/outputs510',headers={'X-AVS-Session':req['nonce']})
   rows=json.load(urllib.request.urlopen(request,timeout=3))['outputs'];self.assertEqual(rows[0]['size'],7);self.assertEqual(rows[0]['path'],'result.png');self.assertIn('modified_ms',rows[0])
   output.unlink();self.assertEqual(json.load(urllib.request.urlopen(request,timeout=3))['outputs'],[])
   async def ws():
    async with aiohttp.ClientSession() as session:
     async with session.ws_connect(url+'/ws') as sock:self.assertEqual(await sock.receive_json(timeout=3),{'type':'status','data':{}})
   asyncio.run(ws());self.assertTrue((scratch/'upstream/main.py').is_file());self.assertTrue((self.root/'comfy-models-v1/models').is_dir());self.assertEqual(b.approved_assets(f.root,req)[0],f.candidate)
  finally:
   p.kill();p.communicate(timeout=5)

if __name__=='__main__':unittest.main()
