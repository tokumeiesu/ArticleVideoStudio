"""Mobile closure tests with real cross-linked ARM64 fixture; never import wheels."""
import importlib.util,json,shutil,sys,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
spec=importlib.util.spec_from_file_location('fixture494',Path(__file__).with_name('comfy_native494.py'));f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
import comfy_native495 as c

class ClosureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        f.NativeTests.setUpClass();cls.addClassCleanup(f.NativeTests.doClassCleanups)
    def setUp(self):
        self.fixture=f.NativeTests();self.fixture.setUp();self.addCleanup(self.fixture.doCleanups)
        self.stage=self.fixture.stage;self.req=dict(self.fixture.req,catalog={},releases={})
        self.target=patch.object(c,'target494',return_value=f.ANDROID);self.target.start();self.addCleanup(self.target.stop)
        self.sites=patch.object(c,'bundled_sites492',return_value=[self.fixture.fixture.site]);self.sites.start();self.addCleanup(self.sites.stop)
        self.add('torch','2.5',['native-helper[fast]>=1'],native=True)
        self.add('native-helper','1.0',['leaf>=1','extra-leaf>=1; extra == "fast"','wrong; sys_platform == "win32"'],['fast'],native=True)
        self.add('extra-leaf','1.0')
    def add(self,name,version,deps=(),extras=(),native=False,tag=None,index_deps=None,files=()):
        tag=tag or ('cp314-cp314-android_26_arm64_v8a' if native else 'py3-none-any')
        fn=f'{name.replace("-","_")}-{version}-{tag}.whl';p=self.stage/fn;module=name.replace('-','_');dist=f'{module}-{version}.dist-info/'
        with zipfile.ZipFile(p,'w') as z:
            z.writestr(module+'/__init__.py','raise RuntimeError("must never execute")')
            if native:z.writestr(module+'/native.so',self.fixture.elf)
            z.writestr(dist+'METADATA',f'Name: {name}\nVersion: {version}\nRequires-Python: >=3\n'+''.join('Requires-Dist: '+x+'\n' for x in deps)+''.join('Provides-Extra: '+x+'\n' for x in extras))
            z.writestr(dist+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: {str(not native).lower()}\nTag: {tag}\n')
            for path,data in files:z.writestr(path,data)
        file=dict(filename=fn,size=p.stat().st_size,digests={'sha256':c.digest(p)},url='https://files.pythonhosted.org/packages/a/'+fn,packagetype='bdist_wheel',yanked=False,requires_python='>=3')
        info=dict(name=name,version=version,requires_dist=list(deps if index_deps is None else index_deps),provides_extra=list(extras),requires_python='>=3')
        raw=json.dumps(dict(info=info,urls=[file]));item=c.metadata495(dict(self.req,name=name,version=version,raw=raw))['release']
        if item['wheel']:
            self.req['releases'][name+'=='+version]=item
            self.req['catalog'][name]=sorted(set(self.req['catalog'].get(name,[])+[version]),key=c.Version,reverse=True)
        return p,file
    def plan(self):return c.plan495(self.req)
    def apply(self):
        d=self.plan();return c.stage495(dict(self.req,id=d['id'],plan=d['plan']))
    def test_recursive_mixed_and_pinned(self):
        r=self.apply();self.assertEqual([x['name'] for x in r['rows']],['extra-leaf','native-helper','torch']);self.assertEqual(r['blockers'],[]);self.assertFalse(r['runtime_ready']);self.assertFalse(r['executed'])
        self.assertEqual(c.status495(self.req),r);self.assertEqual(self.apply(),r);self.assertNotIn('torch',sys.modules)
        site=self.fixture.fixture.candidate/'mobile-closure495'/r['id']/'site';self.assertTrue((site/'torch/native.so').is_file());self.assertTrue((site/'extra_leaf/__init__.py').is_file());self.assertNotIn(str(site),sys.path)
        self.assertIn('native.so',r['link_report']['ambiguous_names']);self.assertFalse(r['link_report']['loader_verified'])
    def test_metadata_demand_recursive(self):
        self.req['catalog'].pop('native-helper');self.assertEqual(self.plan(),dict(state='metadata',name='native-helper',version=None))
        self.req['catalog']['native-helper']=['1.0'];self.req['releases'].pop('native-helper==1.0');self.assertEqual(self.plan(),dict(state='metadata',name='native-helper',version='1.0'))
    def test_backtrack_pinned_conflict(self):
        self.add('torch','2.6',['leaf>=2'],native=True);p=self.plan()['plan'];self.assertEqual(next(x['wheel']['version'] for x in p['rows'] if x['name']=='torch'),'2.5')
    def test_unresolvable_pinned_conflict(self):
        self.add('torch','2.6',['leaf>=2'],native=True);self.req['catalog']['torch']=['2.6']
        with self.assertRaisesRegex(ValueError,'conflict'):self.plan()
    def test_missing_transitive(self):
        self.req['catalog']['extra-leaf']=[];r=self.apply();self.assertIn('no compatible mobile wheel: extra-leaf >=1',r['blockers']);self.assertFalse(r['runtime_ready'])
    def test_metadata_mismatch_keeps_old(self):
        old=self.apply();self.add('torch','2.6',['native-helper[fast]>=1','hidden'],native=True,index_deps=['native-helper[fast]>=1'])
        with self.assertRaisesRegex(ValueError,'metadata differs'):self.apply()
        self.assertEqual(c.status495(self.req),old)
    def test_corrupt_wheel_keeps_old(self):
        old=self.apply();p,_=self.add('torch','2.6',native=True);p.write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash/size'):self.apply()
        self.assertEqual(c.status495(self.req),old)
    def test_cache_tamper(self):
        r=self.apply();site=self.fixture.fixture.candidate/'mobile-closure495'/r['id']/'site';(site/'torch/native.so').write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'altered'):c.status495(self.req)
    def test_shadowing_rejected(self):
        self.add('extra-leaf','1.1',files=[('leaf/override.py','pass')]);self.req['catalog']['extra-leaf']=['1.1']
        with self.assertRaisesRegex(ValueError,'shadowing'):self.apply()
    def test_ios_build_manifest(self):
        with patch.object(c,'target494',return_value=f.IOS):
            self.req['catalog']={};self.req['releases']={}
            self.add('torch','2.5',['extra-leaf>=1'],native=True,tag='cp315-cp315-ios_16_0_arm64_iphoneos');self.add('extra-leaf','1.0')
            r=self.apply();self.assertEqual(len(r['signed_build_inputs']),1);self.assertEqual(r['signed_build_inputs'][0]['name'],'torch');self.assertFalse(r['runtime_ready']);self.assertEqual(len(r['audits']),1)
    def test_metadata_platform_filter(self):
        _,file=self.add('extra-leaf','2.0');bad=dict(file,filename='extra_leaf-2.0-cp314-cp314-manylinux_2_28_aarch64.whl');bad['url']='https://files.pythonhosted.org/packages/a/'+bad['filename'];r=c.metadata495(dict(self.req,name='extra-leaf',raw=json.dumps(dict(info={'name':'extra-leaf'},releases={'2.0':[bad],'1.0':[]}))));self.assertEqual(r['versions'],[])
    def test_link_report(self):
        x=c.link_report495({'a':{'binaries':{'foo/liba.so':{'needed':['libb.so','libc.so'],'page16k_segments':False}}},'b':{'binaries':{'bar/libb.so':{'needed':[],'page16k_segments':True}}}})
        self.assertEqual(x['unresolved_names'],['libc.so']);self.assertEqual(x['non16k'],['foo/liba.so'])
    def test_concatenated_dispatch(self):
        code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py','comfy_native495.py'));self.assertLess(len(code.encode()),100000);ns={};exec(code,ns);r=json.loads(ns['dispatch'](json.dumps(dict(op='mobile_metadata493',name='leaf',raw=json.dumps(dict(info={'name':'leaf'},releases={}))))));self.assertTrue(r['ok'],r)
        # Exercise the actual new dispatch, not only the legacy fallback.
        ns['target494']=lambda:f.ANDROID;ns['bundled_sites492']=lambda:[self.fixture.fixture.site]
        r=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_closure_plan495'))));self.assertTrue(r['ok'],r);self.assertEqual(r['recipe'],self.plan())

if __name__=='__main__':unittest.main(verbosity=2)
