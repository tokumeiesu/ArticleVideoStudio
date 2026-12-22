"""Manager inbox handoff: real file copies and archive extraction; offline distribution fixtures."""
import importlib.util,json,os,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
import comfy_registry485 as m

def load(name):
    s=importlib.util.spec_from_file_location(name,Path(__file__).with_name(name+'.py'));mod=importlib.util.module_from_spec(s);s.loader.exec_module(mod);return mod
registry=load('comfy_registry485');github=load('comfy_github488')
A='a'*32;SHA='b'*40
class ImportTests(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.base=Path(t.name);self.session=m.manager_session490(self.base,A,create=True);self.custom=self.session/'custom_nodes';self.custom.mkdir();self.models=self.session/'models';self.models.mkdir()
    def registry(self,name='demo',ver='1.0.0',folder='anything'):
        p=self.custom/folder;p.mkdir();(p/'__init__.py').write_text('raise RuntimeError("LOCAL COPY MUST NOT RUN")');(p/'.tracking').write_text('__init__.py\npyproject.toml');(p/'pyproject.toml').write_text(f'[project]\nname="{name}"\nversion="{ver}"\n');return p
    def github(self,packed=False):
        p=self.custom/'localname';p.mkdir();(p/'__init__.py').write_text('raise RuntimeError("LOCAL COPY MUST NOT RUN")');g=p/'.git';g.mkdir();(g/'config').write_text('[remote "origin"]\n url = https://github.com/Owner/Demo.git\n');(g/'HEAD').write_text('ref: refs/heads/main\n')
        if packed:(g/'packed-refs').write_text('# pack\n'+SHA+' refs/heads/main\n')
        else:(g/'refs/heads').mkdir(parents=True);(g/'refs/heads/main').write_text(SHA+'\n')
        return p
    def model(self,name='x.safetensors',data=b'fixture data'):
        p=self.models/'checkpoints'/name;p.parent.mkdir(exist_ok=True);p.write_bytes(data);return p
    def plan(self):return m.manager_plan490(self.base,A)
    def req(self,**kw):
        p=self.plan();return dict(op='comfy_registry_manager_stage490',session=A,approved=True,nodes=[n for n in p['nodes'] if n['state']=='missing'],models=[n for n in p['models'] if n['state']=='missing'])|kw
    def test_persistent_session_unique(self):
        self.assertEqual(m.manager_session490(self.base),self.session)
        with self.assertRaises(FileExistsError):m.manager_session490(self.base,A,create=True)
        with self.assertRaises(ValueError):m.manager_session490(self.base,'../escape')
        self.assertEqual(m.manager_plan490(self.base)['session'],A)
    def test_registry_and_github_metadata(self):
        self.registry();self.github(packed=True);p=self.plan();self.assertEqual(len(p['nodes']),2);self.assertEqual(p['nodes'][0]['id'],'demo');self.assertEqual(p['nodes'][1]['version'],SHA);self.assertEqual(p['nodes'][1]['repo'],'owner/demo');self.assertFalse(p['executed']);self.assertEqual(p['skipped'],[])
    def test_registry_reacquires_not_local_copy(self):
        self.registry();f=registry.RegistryTests();f.setUp();self.addCleanup(f.doCleanups)
        with patch.object(m,'dependency_plan',return_value={'packages':2}) as dep:
            r=m.dispatch(self.base,self.base,self.req(prepare_dependencies=True));self.assertEqual(len(r['acquired']),1);self.assertEqual(r['errors'],[]);self.assertEqual(r['dependency'],{'packages':2});self.assertEqual(dep.call_args.args[2]['op'],'comfy_registry_dependencies485')
        n=m.candidates(self.base)[0];p=self.base/'comfy-registry485/node-demo'/('1.0.0-'+n['sha256'])/'tree/__init__.py';self.assertNotIn('LOCAL COPY',p.read_text());self.assertEqual(self.plan()['nodes'][0]['state'],'cached')
    def test_github_reacquires_exact_commit(self):
        self.github();data=github.archive(SHA)
        with patch.object(m,'github_json488',return_value={'sha':SHA}) as api,patch.object(m,'fetch',side_effect=lambda u,h,l,o:o.write(data)) as fetch:
            r=m.dispatch(self.base,self.base,self.req());self.assertEqual(r['errors'],[]);self.assertEqual(r['acquired'][0]['version'],SHA);api.assert_called_with('/repos/owner/demo/commits/'+SHA);self.assertIn(SHA,fetch.call_args.args[0]);self.assertFalse(r['acquired'][0]['github']['track_default'])
    def test_model_copy_and_no_overwrite(self):
        self.model();self.model('x.ckpt');p=self.plan();self.assertEqual(len(p['models']),1);self.assertEqual(len(p['skipped']),1)
        r=m.dispatch(self.base,self.base,self.req());self.assertEqual(len(r['models']),1);dest=self.base/'comfy-models-v1/models/checkpoints/x.safetensors';self.assertEqual(dest.read_bytes(),b'fixture data');self.assertEqual(self.plan()['models'][0]['state'],'cached');dest.write_bytes(b'existing');self.assertEqual(self.plan()['models'][0]['state'],'conflict');self.assertEqual(dest.read_bytes(),b'existing')
    def test_approval_and_stale_selection(self):
        self.registry();p=self.model();req=self.req()
        with self.assertRaises(ValueError):m.dispatch(self.base,self.base,dict(req,approved=False))
        p.write_bytes(b'changed')
        with self.assertRaises(ValueError):m.dispatch(self.base,self.base,req)
        self.assertEqual(m.candidates(self.base),[])
        with self.assertRaises(ValueError):m.dispatch(self.base,self.base,self.req(models=[dict(req['models'][0],path='../escape')]))
    def test_conflicting_registry_and_duplicate(self):
        self.registry();f=registry.RegistryTests();f.setUp();self.addCleanup(f.doCleanups);m.stage(self.base,'demo');(self.custom/'anything/pyproject.toml').write_text('[project]\nname="demo"\nversion="2.0.0"');self.assertEqual(self.plan()['nodes'][0]['state'],'conflict');self.registry(folder='duplicate');self.assertTrue(all(n['state']=='conflict' for n in self.plan()['nodes']));self.assertEqual(m.candidates(self.base)[0]['version'],'1.0.0')
    def test_links_and_malformed_metadata(self):
        p=self.github();(p/'.git/config').write_text('[remote "origin"]\nurl=https://invalid.test/owner/repo');self.registry(folder='bad',ver='wrong');self.model('good.gguf');outside=self.base/'outside';outside.write_bytes(b'x');(self.models/'checkpoints/linked.gguf').symlink_to(outside)
        plan=self.plan();self.assertEqual(plan['nodes'],[]);self.assertEqual(len(plan['skipped']),3);self.assertEqual(len(plan['models']),1)
    def test_atomic_copy_failure_no_partial(self):
        self.model();req=self.req();target=self.base/'comfy-models-v1/models/checkpoints';target.mkdir(parents=True)
        with patch('os.link',side_effect=OSError('no link')):r=m.dispatch(self.base,self.base,req)
        self.assertEqual(len(r['errors']),1);self.assertEqual(list(target.iterdir()),[])
    def test_private_host_dispatch(self):
        import dependency_setup
        self.registry();old=sys.path[:];sys.path[0]=str(self.base/'installed/lib/python3.13')
        try:
            r=json.loads(dependency_setup.dispatch(json.dumps(dict(op='comfy_registry_manager_plan490',session=A))))
            self.assertTrue(r['ok'],r);self.assertEqual(r['nodes'][0]['id'],'demo')
            r=json.loads(dependency_setup.dispatch(json.dumps(dict(op='comfy_registry_manager_stage490',session=A,approved=False))))
            self.assertFalse(r['ok'])
        finally:sys.path[:]=old
    def test_multichunk_model_copy(self):
        data=b'0123456789abcdef'*(200000);self.model('large.gguf',data)
        r=m.dispatch(self.base,self.base,self.req());self.assertEqual(len(r['models']),1)
        self.assertEqual((self.base/'comfy-models-v1/models/checkpoints/large.gguf').read_bytes(),data)
if __name__=='__main__':unittest.main()
