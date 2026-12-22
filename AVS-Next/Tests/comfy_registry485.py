import io,json,stat,sys,tempfile,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
import importlib.util
spec=importlib.util.spec_from_file_location('dependency_fixture485',Path(__file__).with_name('comfy_dependencies484.py'))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
import comfy_registry485 as m

class RegistryTests(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.base=Path(t.name)
        self.ver='1.0.0';self.payload=self.zip();self.calls=[]
        self.api_patch=patch.object(m,'api',side_effect=self.api);self.api_patch.start();self.addCleanup(self.api_patch.stop)
        self.fetch_patch=patch.object(m,'fetch',side_effect=self.fetch);self.fetch_patch.start();self.addCleanup(self.fetch_patch.stop)
    def zip(self,extra=()):
        f=io.BytesIO()
        with zipfile.ZipFile(f,'w') as z:
            z.writestr('__init__.py','raise RuntimeError("do not execute")');z.writestr('requirements.txt','leaf>=1\n# comment\n')
            for n,v in extra:z.writestr(n,v)
        return f.getvalue()
    def api(self,path,query):
        self.calls.append((path,query));return dict(node_id='demo',version=self.ver,status='NodeVersionStatusActive',deprecated=False,downloadUrl='https://cdn.comfy.org/p/demo/'+self.ver+'/node.zip',dependencies=['future[extra]>=2'])
    def fetch(self,url,host,limit,out):out.write(self.payload)
    def test_search(self):
        with patch.object(m,'api',return_value={'nodes':[{'id':'demo','name':'Demo','latest_version':{'version':'1.0.0'}},{'id':'blocked','status':'NodeStatusBanned'}],'total':2}) as api:
            self.assertEqual(m.search('demo')['nodes'][0]['id'],'demo');self.assertEqual(len(m.search('demo')['nodes']),1);api.assert_called_with('/nodes/search',dict(search='demo',page=1,limit=20,include_banned='false'))
    def test_stage_list_update(self):
        r=m.stage(self.base,'demo','1.0.0');self.assertFalse(r['executed']);self.assertEqual(r['requirements'],['future[extra]>=2','leaf>=1']);self.assertEqual(m.candidates(self.base)[0]['version'],'1.0.0');self.assertTrue(m.stage(self.base,'demo')['reused'])
        self.ver='2.0.0';self.assertEqual(m.refresh(self.base)['nodes'][0]['version'],'2.0.0');self.assertEqual(len([p for p in (self.base/'comfy-registry485/node-demo').iterdir() if p.is_dir()]),2)
        self.ver='1.0.0';self.assertEqual(m.refresh(self.base)['nodes'][0]['version'],'2.0.0')
    def test_failed_update_keeps_candidate(self):
        r=m.stage(self.base,'demo');self.ver='2.0.0';self.payload=b'bad';res=m.refresh(self.base);self.assertEqual(len(res['errors']),1);self.assertEqual(m.candidates(self.base)[0]['sha256'],r['sha256']);self.assertEqual(m.candidates(self.base)[0]['version'],'1.0.0')
    def test_unsafe_archive(self):
        for n in ['../escape','a/../../escape','__INIT__.py','C:/escape']:
            self.payload=self.zip([(n,'x')]);self.assertRaises(ValueError,m.stage,self.base,'demo')
        info=zipfile.ZipInfo('link');info.create_system=3;info.external_attr=(stat.S_IFLNK|0o777)<<16;self.payload=self.zip([(info,'../x')]);self.assertRaises(ValueError,m.stage,self.base,'demo')
        self.assertEqual(m.candidates(self.base),[])
    def test_bad_identity_or_status(self):
        for n in ['../demo','CON','bad/one']:
            self.assertRaises(ValueError,m.stage,self.base,n)
        with patch.object(m,'api',return_value={'status':'NodeVersionStatusFlagged'}):self.assertRaises(ValueError,m.stage,self.base,'demo')
        with patch.object(m,'api',return_value={'status':'NodeVersionStatusActive','version':'1.0.0','node_id':'other'}):self.assertRaises(ValueError,m.stage,self.base,'demo')
        self.assertRaises(ValueError,m.url_ok,'https://cdn.comfy.org.evil/a/node.zip','cdn.comfy.org')
    def test_tamper(self):
        r=m.stage(self.base,'demo');p=self.base/'comfy-registry485/node-demo'/('1.0.0-'+r['sha256'])/'tree/__init__.py';p.write_text('changed');self.assertRaises(ValueError,m.candidates,self.base)
    def test_combined_dependencies_real_wheels(self):
        f=fixture.DependencyTests();f.setUp();self.addCleanup(f.doCleanups)
        f.add('node-only','1.0');self.payload=self.zip([('README.md','x')]);m.stage(f.base,'demo')
        # Add one Registry-only dependency to the actual archive of another release.
        self.ver='2.0.0';self.payload=self.zip();
        with patch.object(m,'release',return_value=dict(id='demo',version=self.ver,url='https://cdn.comfy.org/p/demo/2.0.0/node.zip',requirements=['node-only==1.0'])):m.stage(f.base,'demo')
        old=f.stage();req=dict(f.req,op='comfy_registry_dependencies485');r=m.dependency_plan(f.f.root,f.base,req);self.assertEqual(r['packages'],4);self.assertFalse(r['runtime_ready']);self.assertEqual(f.stage()['dependency_id'],old['dependency_id']);store=f.base/'comfy-registry485/combined-dependencies';receipt=(store/'ready.json').read_bytes();self.assertIn(b'node-only',receipt)
        self.ver='3.0.0'
        with patch.object(m,'release',return_value=dict(id='demo',version=self.ver,url='https://cdn.comfy.org/p/demo/3.0.0/node.zip',requirements=['torch>=99'])):m.stage(f.base,'demo')
        with self.assertRaises((ValueError,RuntimeError)):m.dependency_plan(f.f.root,f.base,req)
        self.assertEqual((store/'ready.json').read_bytes(),receipt)
    def test_unsupported_requirement(self):
        f=fixture.DependencyTests();f.setUp();self.addCleanup(f.doCleanups)
        with patch.object(m,'release',return_value=dict(id='demo',version='1.0.0',url='https://cdn.comfy.org/p/demo/1.0.0/node.zip',requirements=['bad @ https://example.com/bad.whl'])):m.stage(f.base,'demo')
        self.assertRaises(ValueError,m.dependency_plan,f.f.root,f.base,dict(f.req,op='comfy_registry_plan485'))

if __name__=='__main__':unittest.main()
