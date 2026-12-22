"""Mocked PyPI transport, real wheel acquisition/staging; no mobile runtime claims."""
import hashlib,io,json,os,sys,tempfile,unittest,zipfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import comfy_torch_bundle498 as fixture
import torch_acquire499 as a
B=fixture.b;ASSETS=fixture.ASSETS

class AcquireTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        fixture.BundleTests.setUpClass()
        cls.addClassCleanup(fixture.BundleTests.doClassCleanups)
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=Path(t.name)
        self.source=self.root/'Source';self.source.mkdir();self.cache=self.root/'cache';self.archive=self.root/'python.zip'
        with zipfile.ZipFile(self.archive,'w') as z:z.writestr('lib/python3.14/encodings/__init__.py','pass')
        self.catalog={};self.files={};self.calls=[];self.transfers=[]
    def wheel(self,name='torch',version='2.5',tag='cp314-cp314-android_26_arm64_v8a',deps=(),requires='>=3',yanked=False):
        f=SimpleNamespace(root=self.root,elf=fixture.BundleTests.elf)
        p=fixture.BundleTests.make(f,name,version,tag,deps,requires)
        w=dict(filename=p.name,size=p.stat().st_size,digests={'sha256':B.digest(p)},url='https://files.pythonhosted.org/packages/test/'+p.name,packagetype='bdist_wheel',requires_python=requires,yanked=yanked)
        self.files[p.name]=p
        self.catalog.setdefault(name,{})[version]=dict(info=dict(name=name,version=version,requires_dist=list(deps),requires_python=requires),urls=[w]);return w
    def fetch(self,n,v=None):
        self.calls.append((n,v));r=self.catalog.get(n,{})
        if v:return r[v]
        return dict(info={'name':n},releases={k:x['urls'] for k,x in r.items()})
    def transfer(self,w,path):
        self.transfers.append(w['filename']);path.write_bytes(self.files[w['filename']].read_bytes())
    def acquire(self):return a.acquire(self.cache,ASSETS,fetch=self.fetch,transfer=self.transfer)
    def test_download_and_real_bundle_and_reuse(self):
        self.wheel(deps=['helper>=1; sys_platform == "android"','desktop-only; sys_platform == "linux"']);self.wheel('helper','1.0','py3-none-any')
        lock=self.acquire();self.assertEqual(len(self.transfers),2);self.assertEqual(self.acquire(),lock);self.assertEqual(len(self.transfers),2)
        r=B.stage(lock.resolve(),self.archive,ASSETS);self.assertFalse(r['runtime_ready']);self.assertEqual(len(r['wheels']),2)
        self.assertNotIn(('desktop-only',None),self.calls)
        with zipfile.ZipFile(self.archive) as z:self.assertIn(B.PREFIX+'site/torch/lib/libtorch_python.so',z.namelist())
    def test_wrong_platform_and_pure_torch_not_downloaded(self):
        self.wheel(version='2.6',tag='cp314-cp314-manylinux_2_28_aarch64');self.wheel(version='2.7',tag='py3-none-any');self.wheel(version='2.8',tag='cp314-cp314-android_28_arm64_v8a');self.wheel(version='2.9',yanked=True)
        with self.assertRaisesRegex(a.Unavailable,'No compatible'):self.acquire()
        self.assertEqual(self.transfers,[])
    def test_older_complete_closure(self):
        self.wheel(version='2.6',deps=['missing-native']);self.wheel(version='2.5',deps=['helper==1.0']);self.wheel('helper','1.0','py3-none-any')
        lock=json.loads(self.acquire().read_text());self.assertEqual(next(w['version'] for w in lock['wheels'] if w['name']=='torch'),'2.5')
    def test_no_complete_closure_no_download(self):
        self.wheel(deps=['missing-native'])
        with self.assertRaises(ValueError):self.acquire()
        self.assertFalse(self.transfers)
    def test_bad_identity(self):
        self.wheel();self.catalog['torch']['2.5']['info']['name']='other'
        with self.assertRaisesRegex(ValueError,'identity'):self.acquire()
    def test_download_hash_failure_preserves_old(self):
        self.wheel();old=self.acquire();old_bytes=old.read_bytes();self.wheel(version='2.6')
        with self.assertRaisesRegex(ValueError,'identity'):
            a.acquire(self.cache,ASSETS,fetch=self.fetch,transfer=lambda w,p:p.write_bytes(b'bad'))
        self.assertEqual(old.read_bytes(),old_bytes);self.assertFalse(any(p.name.startswith('.torch499-') for p in self.cache.iterdir()))
    def test_modified_cache_rejected(self):
        self.wheel();p=self.acquire();next(p.parent.glob('*.whl')).write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'identity'):self.acquire()
    def test_modes_and_explicit_lock(self):
        ctx=SimpleNamespace(source=self.source)
        with patch.dict(os.environ,{B.LOCK_ENV:'',a.MODE_ENV:'auto'}),patch.object(a,'acquire',side_effect=a.Unavailable('not published')):
            self.assertIsNone(a.prepare(ctx,self.archive))
        with patch.dict(os.environ,{B.LOCK_ENV:'',a.MODE_ENV:'1'}),patch.object(a,'acquire',side_effect=a.Unavailable('not published')):
            with self.assertRaisesRegex(RuntimeError,'required'):a.prepare(ctx,self.archive)
        with patch.dict(os.environ,{B.LOCK_ENV:'',a.MODE_ENV:'0'}),patch.object(a,'acquire') as acquire:self.assertIsNone(a.prepare(ctx,self.archive));acquire.assert_not_called()
        with patch.dict(os.environ,{B.LOCK_ENV:'/explicit',a.MODE_ENV:'0'}),patch.object(B,'prepare',return_value='explicit') as explicit:self.assertEqual(a.prepare(ctx,self.archive),'explicit');explicit.assert_called_once()
    def test_manager_cache(self):
        home=self.root/'AVS';(home/'UniversalManager').mkdir(parents=True);r=home/'AVS-Next-Releases/Build-foo/android/Source';r.mkdir(parents=True)
        self.assertEqual(a.cache_root(r),home/'UniversalManager/Toolchains/Next/AndroidTorch499')
    def test_transport_bound_and_origin(self):
        class Reply(io.BytesIO):
            def __init__(self,data,url):super().__init__(data);self.url=url
            def geturl(self):return self.url
        data=b'abc';url='https://files.pythonhosted.org/packages/test/file.whl';w={'url':url,'size':3,'sha256':hashlib.sha256(data).hexdigest()}
        p=self.root/'test.whl';a.download(w,p,opener=lambda u:Reply(data,u));self.assertEqual(p.read_bytes(),data)
        with self.assertRaisesRegex(ValueError,'declared size'):a.download(w,self.root/'bad.whl',opener=lambda u:Reply(data+b'd',u))
        with self.assertRaisesRegex(ValueError,'origin'):a.download({**w,'url':'http://evil.test/x'},self.root/'no.whl')
        with self.assertRaisesRegex(ValueError,'endpoint'):a.catalog_json('torch',opener=lambda u:Reply(b'{}','https://evil.test/'))
    def test_build_record_and_wiring(self):
        root=fixture.ROOT
        self.assertIn('torch_acquire499.prepare(ctx,out/ASSET)',(root/'Adapters/Android/python_build263.py').read_text())
        self.assertIn("record['torch']=torch",(root/'Tools/build.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
