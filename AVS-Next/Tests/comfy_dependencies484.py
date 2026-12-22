"""Offline wheel index and real extraction, no actual upstream execution."""
import hashlib,io,json,sys,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
import importlib.util
spec=importlib.util.spec_from_file_location("frontend_fixture484",Path(__file__).with_name("comfy_frontend481.py"))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
ASSETS=fixture.ASSETS;digest=fixture.digest
import comfy_dependencies484 as m

class Response(io.BytesIO):
    status=200
    def __init__(self,data):super().__init__(data);self.headers={'Content-Length':str(len(data))}

class DependencyTests(unittest.TestCase):
    def setUp(self):
        f=fixture.FrontendTests();f.setUp();self.addCleanup(f.doCleanups);self.f=f
        self.base=f.root.parent/'private-python-v1';self.site=self.base/'native-torch-v1/installed/site';self.site.mkdir(parents=True)
        self.descriptor={'packages':[{'name':'torch','version':'2.5.1'}]}
        p=self.site/'torch-2.5.1.dist-info';p.mkdir();(p/'METADATA').write_text('Name: torch\nVersion: 2.5.1\n')
        extra=[('comfyui_frontend_package-1.99.0.dist-info/WHEEL','Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n'),('comfyui_frontend_package-1.99.0.dist-info/RECORD','')]
        wheel=f.wheel(extra);f.install(wheel)
        receipt=json.loads((f.candidate/'receipt.json').read_text());self.req=dict(commit=f.commit,source_sha256=receipt['sha256'],wheel_sha256=digest(wheel))
        self.index={};self.data={};self.calls=[]
        self.add('comfyui-frontend-package','1.99.0',data=wheel.read_bytes())
        self.add('future','2.0',deps=('leaf>=1; extra == "extra"',),extras=('extra',));self.add('leaf','1.0')
        for obj,name,kw in [(m.nt,'record',dict(return_value=self.descriptor)),(m.ds,'release',dict(side_effect=self.release)),(m.ext,'response',dict(side_effect=lambda url:Response(self.data[url])))]:
            p=patch.object(obj,name,**kw);p.start();self.addCleanup(p.stop)
    def add(self,name,version,deps=(),extras=(),data=None,actual_deps=None,tag='py3-none-any'):
        mod=name.replace('-','_');filename=f'{mod}-{version}-{tag}.whl';meta=f'{mod}-{version}.dist-info/'
        if data is None:
            buf=io.BytesIO()
            with zipfile.ZipFile(buf,'w') as z:
                z.writestr(meta+'METADATA',f'Name: {name}\nVersion: {version}\nRequires-Python: >=3.9\n'+''.join('Requires-Dist: '+d+'\n' for d in (deps if actual_deps is None else actual_deps))+''.join('Provides-Extra: '+e+'\n' for e in extras))
                z.writestr(meta+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: {tag}\n');z.writestr(meta+'RECORD','');z.writestr(mod+'/__init__.py','raise AssertionError("never import during installation")')
            data=buf.getvalue()
        url='https://files.pythonhosted.org/packages/fixture/'+filename;self.data[url]=data
        file=dict(filename=filename,url=url,size=len(data),digests={'sha256':hashlib.sha256(data).hexdigest()},packagetype='bdist_wheel',yanked=False,requires_python='>=3.9')
        self.index.setdefault(name,{})[version]=dict(info=dict(name=name,version=version,requires_dist=list(deps),provides_extra=list(extras),requires_python='>=3.9'),urls=[file])
    def release(self,n,v=None):
        self.calls.append((n,v));rows=self.index[n]
        return rows[v] if v is not None else dict(info=next(iter(rows.values()))['info'],releases={k:r['urls'] for k,r in rows.items()})
    def stage(self,**kw):return m.stage(self.f.root,self.base,dict(self.req,**kw))
    def pointer(self):return self.f.candidate/'dependencies484/ready.json'
    def test_stage_cache_and_launch(self):
        r=self.stage();self.assertEqual(r['packages'],3);self.assertFalse(r['runtime_ready']);self.assertFalse(r['executed']);self.assertNotIn('future',sys.modules)
        row=json.loads(self.pointer().read_text());self.assertEqual(row['plan']['extras'],{'future':['extra']});self.assertEqual(row['id'],r['dependency_id']);self.assertNotIn('torch',[d['name'] for d in row['plan']['wheels']['packages']]);self.calls.clear()
        self.assertTrue(self.stage()['reused']);self.assertFalse(self.calls)
        scratch=self.base/'job';scratch.mkdir();sites=m.launch_sites(self.f.root,self.base,dict(self.req,dependency_id=r['dependency_id']),scratch)
        self.assertEqual(sites[0],self.site);self.assertTrue((sites[1]/'future/__init__.py').exists());self.assertTrue((sites[1]/'comfyui_frontend_package/static/index.html').exists());self.assertNotIn('leaf',sys.modules)
    def test_failed_update_preserves_previous(self):
        r=self.stage();old=self.pointer().read_bytes();self.add('future','3.0',extras=('extra',),actual_deps=('missing==1',))
        with self.assertRaises(ValueError):self.stage(force=True)
        self.assertEqual(self.pointer().read_bytes(),old);self.assertEqual(m.status(self.f.root,self.base,self.req)['dependency_id'],r['dependency_id'])
    def test_cache_tamper_and_repair(self):
        r=self.stage();row=json.loads(self.pointer().read_text());d=row['plan']['wheels']['packages'][0];p=self.pointer().parent/row['id']/(d['sha256']+'.whl');p.write_bytes(b'bad')
        with self.assertRaises(ValueError):m.status(self.f.root,self.base,self.req)
        self.assertEqual(self.stage()['dependency_id'],r['dependency_id']);self.assertEqual(digest(p),d['sha256'])
    def test_frontend_hash_mismatch(self):
        self.add('comfyui-frontend-package','1.99.0')
        with self.assertRaisesRegex(ValueError,'frontend dependency wheel differs'):self.stage()
        self.assertFalse(self.pointer().exists())
    def test_changed_identity_and_launch_approval(self):
        r=self.stage();scratch=self.base/'job';scratch.mkdir()
        with self.assertRaisesRegex(ValueError,'candidate changed'):m.launch_sites(self.f.root,self.base,dict(self.req,dependency_id='0'*64),scratch)
        self.descriptor['packages'][0]['version']='2.6.0';self.assertIsNone(m.status(self.f.root,self.base,self.req)['dependency_id'])
    def test_incompatible_and_abi(self):
        self.add('future','3.0',deps=('torch>=99',),extras=('extra',));self.add('future','4.0',extras=('extra',),tag='cp39-cp39-win_amd64')
        r=self.stage();row=json.loads(self.pointer().read_text());self.assertEqual(next(d['version'] for d in row['plan']['wheels']['packages'] if d['name']=='future'),'2.0');self.assertEqual(r['packages'],3)
    def test_root_closure_actual_metadata(self):
        # Metadata lying about root extras must fail even when other wheels resolve.
        self.add('future','3.0',extras=('extra',),actual_deps=('unlocked==1; extra == "extra"',))
        with self.assertRaises(ValueError):self.stage()
        self.assertFalse(self.pointer().exists())
    def test_dispatch(self):
        old=sys.path[:];sys.path[0]=str(self.base/'installed/lib/python3.13')
        try:
            result=json.loads(m.ds.dispatch(json.dumps(dict(self.req,op='comfy_dependencies_stage484'))));self.assertTrue(result['ok'],result);self.assertEqual(result['packages'],3)
        finally:sys.path[:]=old

if __name__=='__main__':unittest.main()
