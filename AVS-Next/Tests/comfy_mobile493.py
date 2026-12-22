"""Mobile pure wheel staging tests, no real PyPI or downloaded code execution."""
import importlib.util,json,os,sys,tempfile,unittest,zipfile,stat
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import comfy_mobile493 as m
spec=importlib.util.spec_from_file_location('fixture493',Path(__file__).with_name('comfy_frontend481.py'));f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)

class MobileDependencyTests(unittest.TestCase):
    def setUp(self):
        self.fixture=f.FrontendTests();self.fixture.setUp();self.addCleanup(self.fixture.doCleanups)
        p=self.fixture.wheel();self.fixture.install(p)
        self.root=self.fixture.root;self.candidate=self.fixture.candidate
        self.site=self.candidate/'bundled-test';self.site.mkdir()
        self.stage=self.candidate/'.mobile-download-test';self.stage.mkdir()
        self.req=dict(root=str(self.root),commit=self.fixture.commit,source_sha256=f.digest(self.candidate/'source.zip'),wheel_sha256=f.digest(p),stage=self.stage.name,catalog={'torch':[],'future':['2.0'],'leaf':['1.0']},releases={})
        self.patch=patch.object(m,'bundled_sites492',return_value=[self.site]);self.patch.start();self.addCleanup(self.patch.stop)
        self.make('future','2.0',['leaf>=1; extra == "extra"'],['extra']);self.make('leaf','1.0')
    def make(self,name,version,deps=(),extras=(),extra_files=(),root_pure=True,index_deps=None):
        fn=f'{name}-{version}-py3-none-any.whl';p=self.stage/fn;dist=f'{name}-{version}.dist-info/'
        with zipfile.ZipFile(p,'w') as z:
            z.writestr(name+'/__init__.py','raise RuntimeError("must never execute")')
            z.writestr(dist+'METADATA',f'Metadata-Version: 2.1\nName: {name}\nVersion: {version}\nRequires-Python: >=3.0\n'+''.join('Requires-Dist: '+x+'\n' for x in deps)+''.join('Provides-Extra: '+x+'\n' for x in extras))
            z.writestr(dist+'WHEEL','Wheel-Version: 1.0\nRoot-Is-Purelib: '+str(root_pure).lower()+'\nTag: py3-none-any\n')
            for path,data in extra_files:z.writestr(path,data)
        meta=dict(name=name,version=version,requires_dist=list(deps if index_deps is None else index_deps),provides_extra=list(extras),requires_python='>=3.0')
        file=dict(filename=fn,size=p.stat().st_size,digests={'sha256':m.digest(p)},url='https://files.pythonhosted.org/packages/a/'+fn,packagetype='bdist_wheel',yanked=False,requires_python='>=3.0')
        self.req['releases'][name+'=='+version]=m.metadata493(dict(name=name,version=version,raw=json.dumps(dict(info=meta,urls=[file]))))['release'];return p,file
    def plan(self):return m.plan493(self.req)
    def apply(self):
        p=self.plan();return m.stage493(dict(self.req,plan=p['plan'],id=p['id']))
    def test_stage_and_status(self):
        r=self.apply();self.assertEqual(r['packages'],2);self.assertTrue(any('torch' in x for x in r['blockers']));self.assertFalse(r['runtime_ready']);self.assertFalse(r['executed']);self.assertEqual(m.status493(self.req),r)
        dest=self.candidate/'mobile-dependencies493'/r['id']/'site';self.assertTrue((dest/'future/__init__.py').is_file());self.assertNotIn('future',sys.modules);self.assertNotIn(str(dest),sys.path)
        self.assertEqual(self.apply(),r)
    def test_metadata_demand(self):
        del self.req['catalog']['future'];self.assertEqual(self.plan(),dict(state='metadata',name='future',version=None))
        self.req['catalog']['future']=['2.0'];del self.req['releases']['future==2.0'];self.assertEqual(self.plan(),dict(state='metadata',name='future',version='2.0'))
    def test_bundled_native_is_fixed(self):
        d=self.site/'torch-2.5.dist-info';d.mkdir();(d/'METADATA').write_text('Name: torch\nVersion: 2.5\nRequires-Dist: leaf>=1\n')
        self.assertFalse(self.apply()['issues'])
    def test_native_platform_and_python_filters(self):
        _,file=self.make('leaf','1.0');native=dict(file,filename='leaf-1.0-cp313-cp313-android_24_arm64_v8a.whl');native['url']='https://files.pythonhosted.org/packages/a/'+native['filename']
        old=dict(file,requires_python='<2');r=m.metadata493(dict(name='leaf',raw=json.dumps(dict(info={'name':'leaf'},releases={'1.0':[native,old]}))))
        self.assertEqual(r['versions'],[])
    def test_failure_keeps_old_pointer(self):
        old=self.apply();self.make('future','2.0',['leaf>=1; extra == "extra"'],['extra'],[('future/native.so',b'bad')]);
        with self.assertRaisesRegex(ValueError,'unsupported/native'):self.apply()
        self.assertEqual(m.status493(self.req)['id'],old['id'])
    def test_hash_mismatch(self):
        (self.stage/'leaf-1.0-py3-none-any.whl').write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash/size'):self.apply()
        self.assertIsNone(m.status493(self.req)['id'])
    def test_malicious_archive(self):
        for bad in ('../outside','leaf/../outside','leaf/start.pth','os.py'):
            self.make('leaf','1.0',extra_files=[(bad,'bad')]);
            with self.assertRaises(ValueError):self.apply()
    def test_metadata_mismatch(self):
        self.make('leaf','1.0',['unreported'],index_deps=[])
        with self.assertRaisesRegex(ValueError,'metadata differs'):self.apply()
    def test_purelib_and_symlink(self):
        self.make('leaf','1.0',root_pure=False)
        with self.assertRaisesRegex(ValueError,'purelib'):self.apply()
        i=zipfile.ZipInfo('leaf/link');i.create_system=3;i.external_attr=(stat.S_IFLNK|0o777)<<16;self.make('leaf','1.0',extra_files=[(i,'outside')]);
        with self.assertRaisesRegex(ValueError,'invalid wheel'):self.apply()
    def test_altered_cache(self):
        r=self.apply();p=self.candidate/'mobile-dependencies493'/r['id']/'site/leaf/__init__.py';p.write_text('pass')
        with self.assertRaisesRegex(ValueError,'altered'):m.status493(self.req)
    def test_backtracking_and_extras(self):
        # future 2.1 conflicts with leaf root; solver must select 2.0 instead.
        self.make('future','2.1',['leaf>=2; extra == "extra"'],['extra']);self.req['catalog']['future']=['2.1','2.0'];self.make('leaf','2.0');self.req['catalog']['leaf']=['2.0','1.0']
        roots=['future[extra]>=2','leaf<2'];r=m.solve493(roots,{},'1.99.0',self.req['catalog'],self.req['releases'],m.default_environment());self.assertEqual([(w['name'],w['version']) for w in r['wheels']],[('future','2.0'),('leaf','1.0')])
    def test_snapshot_tamper_refused_at_commit(self):
        snap=m.context_snapshot493(self.req);self.assertEqual(m.plan493(dict(self.req,snapshot=snap)),self.plan())
        snap['roots']=[];snap['identity']['requirements_sha256']=m.stable493([])
        draft=m.plan493(dict(self.req,snapshot=snap))
        with self.assertRaisesRegex(ValueError,'candidate changed'):m.stage493(dict(self.req,plan=draft['plan'],id=draft['id'],snapshot=snap))
    def test_native_magic_and_wrong_tag(self):
        self.make('leaf','1.0',extra_files=[('leaf/renamed.bin',b'\x7fELF'+b'x'*100)])
        with self.assertRaisesRegex(ValueError,'native binary'):self.apply()
    def test_pure_conflict_not_native_blocker(self):
        with self.assertRaisesRegex(ValueError,'version/extra conflict'):
            m.solve493(['leaf<1','leaf>=1'],{},'1.99.0',self.req['catalog'],self.req['releases'],m.default_environment())
    def test_concatenated_dispatch(self):
        ns={};code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py'));self.assertLess(len(code.encode()),100000);exec(code,ns)
        raw=dict(op='mobile_metadata493',name='leaf',raw=json.dumps(dict(info={'name':'leaf'},releases={})));r=json.loads(ns['dispatch'](json.dumps(raw)));self.assertTrue(r['ok'],r);self.assertEqual(r['recipe']['versions'],[])

if __name__=='__main__':unittest.main(verbosity=2)
