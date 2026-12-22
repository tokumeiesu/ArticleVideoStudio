"""Offline combined desktop Manager/Registry integration; real wheels and loopback fixture."""
import importlib.util,io,json,os,select,shutil,subprocess,sys,tempfile,unittest,urllib.request,zipfile
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('manager_fixture525',Path(__file__).with_name('comfy_manager489.py'))
f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
import comfy_registry485 as r
import comfy_dependencies484 as d
import comfy_backend483 as b

class CombinedTests(unittest.TestCase):
    def setUp(self):
        self.m=f.ManagerTests();self.m.setUp();self.addCleanup(self.m.doCleanups)
        self.root=self.m.root;self.base=self.m.base;self.req=self.m.req;self.ver='1.0.0'
        self.m.f.add('node-leaf','1.0')
        for name,cb in [('release',lambda n,v=None:dict(id=n,version=self.ver,url='https://cdn.comfy.org/p/demo/'+self.ver+'/node.zip',requirements=[])),('fetch',lambda url,host,limit,out:out.write(self.archive()))]:
            p=patch.object(r,name,side_effect=cb);p.start();self.addCleanup(p.stop)
        r.stage(self.base,'demo')
    def archive(self):
        out=io.BytesIO()
        with zipfile.ZipFile(out,'w') as z:
            z.writestr('__init__.py','from node_leaf import VALUE\nNODE_CLASS_MAPPINGS={"DemoFixture": VALUE}\n')
            z.writestr('requirements.txt','node-leaf>=1\n')
        return out.getvalue()
    def stage(self,manager=True):
        req=dict(self.req,manager489=manager,op='comfy_registry_dependencies485');result=r.dependency_plan(self.root,self.base,req)
        return dict(req,approved=True,registry_approved486=True,manager_approved489=manager,manager_registry525=manager,registry_nodes486=result['nodes'],dependency_id=result['dependency_id'])
    def scratch(self):return Path(tempfile.mkdtemp(dir=self.base))
    def test_three_sets_isolated(self):
        standalone=self.m.stage();nodes=self.stage(False);both=self.stage()
        self.assertEqual(len({standalone['dependency_id'],nodes['dependency_id'],both['dependency_id']}),3)
        self.assertEqual(r.combined_status(self.root,self.base,dict(self.req,manager489=False))['dependency_id'],nodes['dependency_id'])
        self.assertEqual(r.combined_status(self.root,self.base,self.req)['dependency_id'],both['dependency_id'])
        self.assertEqual(d.status(self.root,self.base,self.req)['dependency_id'],standalone['dependency_id'])
        sites,_,names=r.launch_combined(self.root,self.base,both,self.scratch());self.assertEqual(names,['demo']);self.assertTrue((sites[1]/'comfyui_manager/__init__.py').exists());self.assertTrue((sites[1]/'node_leaf/__init__.py').exists())
    def test_cross_mode_refused(self):
        req=self.stage();other=self.stage(False)
        with self.assertRaises(ValueError):r.launch_combined(self.root,self.base,dict(req,dependency_id=other['dependency_id']),self.scratch())
        with self.assertRaises(ValueError):r.launch_combined(self.root,self.base,dict(req,manager489=False),self.scratch())
    def test_node_update_invalidates(self):
        req=self.stage();self.ver='2.0.0';r.stage(self.base,'demo');self.assertIsNone(r.combined_status(self.root,self.base,self.req)['dependency_id'])
        with self.assertRaises(ValueError):r.launch_combined(self.root,self.base,req,self.scratch())
    def test_failed_solve_preserves_pointer(self):
        req=self.stage();pointer=r.combined_store525(self.base,self.req)/'ready.json';old=pointer.read_bytes()
        self.m.f.add('node-leaf','2.0',actual_deps=('unavailable==1',))
        with self.assertRaises(ValueError):self.stage()
        self.assertEqual(pointer.read_bytes(),old);self.assertEqual(r.combined_status(self.root,self.base,self.req)['dependency_id'],req['dependency_id'])
    def test_approval_guard(self):
        req=self.stage();cwd=Path.cwd();scratch=self.scratch();nonce='a'*32;(scratch/'avs-backend-heartbeat').write_text(nonce)
        try:
            os.chdir(scratch)
            with patch.object(b.threading,'Thread'):
                for changes in [dict(manager_approved489=False),dict(registry_approved486=False),dict(manager_registry525=False),dict(registry_nodes486=[]),dict(manager489=False)]:
                    with self.assertRaises(ValueError):b.launch(self.root,self.base,dict(req,nonce=nonce,**changes))
        finally:os.chdir(cwd)
    def test_actual_listener_with_manager_and_node(self):
        # The fixture packages have actual Python modules, not just metadata.
        for name,version,code,deps in [('node-leaf','1.0','VALUE="node-loaded"\n',()),('comfyui-manager','4.2.2','VERSION="4.2.2"\n',('manager-leaf>=1',))]:
            mod=name.replace('-','_');meta=f'{mod}-{version}.dist-info/';out=io.BytesIO()
            with zipfile.ZipFile(out,'w') as z:
                z.writestr(meta+'METADATA',f'Name: {name}\nVersion: {version}\nRequires-Python: >=3.9\n'+''.join('Requires-Dist: '+x+'\n' for x in deps))
                z.writestr(meta+'WHEEL','Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n');z.writestr(meta+'RECORD','');z.writestr(mod+'/__init__.py',code)
            self.m.f.add(name,version,deps=deps,data=out.getvalue())
        ff=self.m.f.f;archive=ff.candidate/'source.zip'
        main='''import argparse,asyncio,runpy,json
from pathlib import Path
from aiohttp import web
import comfyui_manager
p=argparse.ArgumentParser()
for x in ['listen','front-end-root','base-directory','models-directory','input-directory','output-directory','temp-directory','user-directory']:p.add_argument('--'+x)
p.add_argument('--port',type=int)
p.add_argument('--extra-model-paths-config')
for x in ['disable-auto-launch','disable-all-custom-nodes','cpu','enable-manager']:p.add_argument('--'+x,action='store_true')
p.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()
assert a.enable_manager and a.disable_all_custom_nodes and a.whitelist_custom_nodes==['demo'] and a.cpu
root=Path(a.base_directory)/'custom_nodes';assert [p.name for p in root.iterdir()]==['demo']
assert Path(a.models_directory)==Path(a.base_directory)/'models'
extra=json.loads(Path(a.extra_model_paths_config).read_text())['avs_shared_models']
assert extra['is_default'] is False and extra['checkpoints']=='checkpoints'
assert (Path(extra['base_path'])/'checkpoints/shared.safetensors').read_bytes()==b'model'
assert not (Path(a.models_directory)/'checkpoints/shared.safetensors').exists()
(Path(a.models_directory)/'checkpoints').mkdir();(Path(a.models_directory)/'checkpoints/new.safetensors').write_bytes(b'new-model')
loaded=runpy.run_path(str(root/'demo/__init__.py'))['NODE_CLASS_MAPPINGS']
async def main():
 app=web.Application()
 async def info(r):return web.json_response(loaded)
 async def version(r):return web.json_response({'version':comfyui_manager.VERSION})
 app.router.add_get('/object_info',info);app.router.add_get('/manager/version',version)
 runner=web.AppRunner(app);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()
asyncio.run(main())
'''
        with zipfile.ZipFile(archive,'w') as z:
            for n,v in {'main.py':main,'nodes.py':'pass','comfy/model_management.py':'pass','requirements.txt':'comfyui-frontend-package==1.99.0\ntorch>=2\nfuture[extra]>=2\n','manager_requirements.txt':'comfyui-manager==4.2.2\n'}.items():z.writestr('ComfyUI-'+ff.commit+'/'+n,v)
        shutil.rmtree(ff.candidate/'prepared480');shutil.rmtree(ff.candidate/'frontend481')
        receipt=ff.candidate/'receipt.json';row=json.loads(receipt.read_text());row.update(sha256=r.digest(archive),bytes=archive.stat().st_size);receipt.write_text(json.dumps(row));self.req['source_sha256']=row['sha256'];ff.install(ff.stage/ff.name)
        req=dict(self.stage(),nonce='b'*32,manager_shared_models526=True);scratch=self.scratch();(scratch/'avs-backend-heartbeat').write_text(req['nonce'])
        shared=self.base/'comfy-models-v1/models/checkpoints/shared.safetensors';shared.parent.mkdir(parents=True);shared.write_bytes(b'model')
        unknown=self.base/'comfy-models-v1/custom_nodes/unknown';unknown.mkdir(parents=True);(unknown/'__init__.py').write_text('raise RuntimeError("unapproved node")')
        assets=f.fixture.ASSETS
        code='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import native_torch as nt;nt.record=lambda _:json.loads(sys.argv[5]);import comfy_backend483 as b;b.launch(Path(sys.argv[2]),Path(sys.argv[3]),json.loads(sys.argv[4]))'
        proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(assets),str(assets/'Packaging-E11c-25.0.zip')]),str(self.root),str(self.base),json.dumps(req),json.dumps(self.m.f.descriptor)],cwd=scratch,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            self.assertTrue(select.select([proc.stdout],[],[],15)[0],'fixture server timeout');line=proc.stdout.readline().strip()
            if not line:self.fail(proc.stderr.read())
            self.assertTrue(line.startswith('AVS_COMFY483 '+req['nonce']+' '),line)
            uri='http://127.0.0.1:'+line.split()[-1]
            for path,expected in [('/object_info',{'DemoFixture':'node-loaded'}),('/manager/version',{'version':'4.2.2'})]:
                with urllib.request.urlopen(uri+path,timeout=5) as response:self.assertEqual(json.load(response),expected)
            session=self.base/'manager-sessions490'/req['nonce'];self.assertTrue((session/'custom_nodes/demo/__init__.py').is_file());self.assertFalse((session/'custom_nodes/unknown').exists())
            plan=r.manager_plan490(self.base,req['nonce']);new=next(n for n in plan['models'] if n['path']=='checkpoints/new.safetensors');self.assertEqual(new['state'],'missing');r.manager_copy_model490(session,self.base,new);self.assertEqual(shared.read_bytes(),b'model');self.assertEqual((shared.parent/'new.safetensors').read_bytes(),b'new-model')
            (session/'custom_nodes/demo/__init__.py').write_text('local change');self.assertIn('NODE_CLASS_MAPPINGS',(self.base/'comfy-registry485/node-demo'/('1.0.0-'+req['registry_nodes486'][0]['sha256'])/'tree/__init__.py').read_text())
        finally:proc.kill();proc.communicate(timeout=5)

if __name__=='__main__':unittest.main()
