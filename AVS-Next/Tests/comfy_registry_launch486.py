"""Fixture-only tests: actual archive/wheel snapshots and approved backend launch."""
import importlib.util, json, os, sys, tempfile, unittest, zipfile, io, subprocess, select, urllib.request
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('registry_fixture485',Path(__file__).with_name('comfy_registry485.py'))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
import comfy_registry485 as m
import comfy_dependencies484 as official

class LaunchTests(unittest.TestCase):
    def setUp(self):
        self.f=fixture.fixture.DependencyTests();self.f.setUp();self.addCleanup(self.f.doCleanups)
        self.base=self.f.base;self.root=self.f.f.root
        self.ver='1.0.0';self.payload=self.archive()
        self.patches=[]
        for name,callback in [('release',self.release),('fetch',lambda url,host,limit,out:out.write(self.payload))]:
            p=patch.object(m,name,side_effect=callback);p.start();self.addCleanup(p.stop)
    def archive(self):
        buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:
            z.writestr('__init__.py','NODE_CLASS_MAPPINGS={"DemoFixture": object}\n')
            z.writestr('requirements.txt','leaf>=1\n')
        return buf.getvalue()
    def release(self,n,v=None):return dict(id=n,version=self.ver,url='https://cdn.comfy.org/p/demo/'+self.ver+'/node.zip',requirements=[])
    def stage(self):
        m.stage(self.base,'demo');r=m.dependency_plan(self.root,self.base,dict(self.f.req,op='comfy_registry_dependencies485'))
        return dict(self.f.req,approved=True,registry_approved486=True,registry_nodes486=r['nodes'],dependency_id=r['dependency_id'])
    def scratch(self):return Path(tempfile.mkdtemp(dir=self.base))
    def test_status_restore_and_snapshot(self):
        req=self.stage();status=m.combined_status(self.root,self.base,self.f.req);self.assertEqual(status['dependency_id'],req['dependency_id']);self.assertFalse(status['executed'])
        sites,runtime,names=m.launch_combined(self.root,self.base,req,self.scratch());self.assertEqual(names,['demo']);self.assertTrue((sites[1]/'leaf/__init__.py').exists());self.assertTrue((runtime/'custom_nodes/demo/__init__.py').is_file());self.assertNotIn('leaf',sys.modules)
        (runtime/'custom_nodes/demo/__init__.py').write_text('runtime edit');self.assertIn('NODE_CLASS_MAPPINGS',(self.base/'comfy-registry485/node-demo'/('1.0.0-'+req['registry_nodes486'][0]['sha256'])/'tree/__init__.py').read_text())
    def test_approval_and_id(self):
        req=self.stage()
        for changes in [dict(approved=False),dict(registry_approved486=False),dict(dependency_id='0'*64),dict(registry_nodes486=[])]:
            with self.assertRaises(ValueError):m.launch_combined(self.root,self.base,dict(req,**changes),self.scratch())
    def test_update_invalidates_approval(self):
        req=self.stage();self.ver='2.0.0';m.stage(self.base,'demo');self.assertIsNone(m.combined_status(self.root,self.base,self.f.req)['dependency_id'])
        with self.assertRaises(ValueError):m.launch_combined(self.root,self.base,req,self.scratch())
        self.assertTrue((self.base/'comfy-registry485/node-demo'/('1.0.0-'+req['registry_nodes486'][0]['sha256'])).is_dir())
    def test_tampered_wheel_refused(self):
        req=self.stage();store=self.base/'comfy-registry485/combined-dependencies';plan=json.loads((store/'ready.json').read_text())['plan'];wheel=plan['wheels']['packages'][0];(store/req['dependency_id']/(wheel['sha256']+'.whl')).write_bytes(b'bad')
        with self.assertRaises(ValueError):m.launch_combined(self.root,self.base,req,self.scratch())
    def test_tampered_node_refused(self):
        req=self.stage();p=self.base/'comfy-registry485/node-demo'/('1.0.0-'+req['registry_nodes486'][0]['sha256'])/'tree/__init__.py';p.write_text('changed')
        with self.assertRaises(ValueError):m.launch_combined(self.root,self.base,req,self.scratch())
    def test_ready_pointer_tamper(self):
        req=self.stage();p=self.base/'comfy-registry485/combined-dependencies/ready.json';row=json.loads(p.read_text());row['id']='0'*64;p.write_text(json.dumps(row))
        with self.assertRaises(ValueError):m.launch_combined(self.root,self.base,req,self.scratch())
    def test_real_listener_with_custom_node_fixture(self):
        try:import aiohttp
        except ImportError:self.skipTest('aiohttp unavailable')
        # Rebuild fixture source before staging so the approved hash binds its actual code.
        f=self.f.f;archive=f.candidate/'source.zip';main='''import argparse,asyncio,runpy\nfrom pathlib import Path\nfrom aiohttp import web\np=argparse.ArgumentParser()\nfor x in ['listen','front-end-root','base-directory','models-directory','input-directory','output-directory','temp-directory','user-directory']:p.add_argument('--'+x)\np.add_argument('--port',type=int)\nfor x in ['disable-auto-launch','disable-all-custom-nodes','cpu']:p.add_argument('--'+x,action='store_true')\np.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()\nassert a.disable_all_custom_nodes and a.whitelist_custom_nodes==['demo'] and a.cpu\nassert Path(a.models_directory).is_dir() and Path(a.output_directory).is_dir()\nroot=Path(a.base_directory)/'custom_nodes';assert [p.name for p in root.iterdir()]==['demo']\nloaded=runpy.run_path(str(root/'demo/__init__.py'))['NODE_CLASS_MAPPINGS']\nasync def main():\n app=web.Application()\n async def info(r):return web.json_response({k:{'input':{}} for k in loaded})\n app.router.add_get('/object_info',info)\n runner=web.AppRunner(app);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()\nasyncio.run(main())\n'''
        # Keep requirements and frontend identity, replace source archive and prepared snapshot.
        with zipfile.ZipFile(archive,'w') as z:
            for n,v in {'main.py':main,'nodes.py':'pass','comfy/model_management.py':'pass','requirements.txt':'comfyui-frontend-package==1.99.0\ntorch>=2\nfuture[extra]>=2\n'}.items():z.writestr('ComfyUI-'+f.commit+'/'+n,v)
        import shutil
        shutil.rmtree(f.candidate/'prepared480');shutil.rmtree(f.candidate/'frontend481')
        receipt=f.candidate/'receipt.json';r=json.loads(receipt.read_text());r.update(sha256=m.digest(archive),bytes=archive.stat().st_size);receipt.write_text(json.dumps(r));self.f.req['source_sha256']=r['sha256'];f.install(f.stage/f.name)
        req=dict(self.stage(),nonce='a'*32);scratch=self.scratch();(scratch/'avs-backend-heartbeat').write_text(req['nonce'])
        # Unapproved shared nodes must not be loaded from the old common directory.
        unknown=self.base/'comfy-models-v1/custom_nodes/unknown';unknown.mkdir(parents=True);(unknown/'__init__.py').write_text('raise RuntimeError("unapproved node executed")')
        assets=fixture.fixture.ASSETS
        code='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import native_torch as nt;nt.record=lambda _:json.loads(sys.argv[5]);import comfy_backend483 as b;b.launch(Path(sys.argv[2]),Path(sys.argv[3]),json.loads(sys.argv[4]))'
        p=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(assets),str(assets/'Packaging-E11c-25.0.zip')]),str(self.root),str(self.base),json.dumps(req),json.dumps(self.f.descriptor)],cwd=scratch,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            self.assertTrue(select.select([p.stdout],[],[],15)[0],'fixture server timeout');line=p.stdout.readline().strip()
            if not line: self.fail(p.stderr.read())
            self.assertTrue(line.startswith('AVS_COMFY483 '+req['nonce']+' '),line)
            with urllib.request.urlopen('http://127.0.0.1:'+line.split()[-1]+'/object_info',timeout=5) as response:self.assertEqual(json.load(response),{'DemoFixture':{'input':{}}})
        finally:p.kill();p.communicate(timeout=5)

if __name__=='__main__':unittest.main()
