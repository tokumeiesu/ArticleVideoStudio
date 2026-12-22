"""Mock PyPI transport, real pure-wheel expansion and structural Mach-O framework staging."""
import hashlib,json,os,struct,sys,tempfile,unittest,zipfile,shutil
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path.insert(0,str(ROOT/'Adapters/iOS'))
import torch_acquire503 as a
import ios_native496 as native
import ios_python_bundle as legacy
class IOS503(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=Path(t.name)
        self.stage=self.root/'stage';self.std=self.stage/'python/lib/python3.15';self.std.mkdir(parents=True);(self.stage/'Frameworks').mkdir();(self.std/'keep.py').write_text('pass');self.cache=self.root/'cache';self.db={};self.paths={};self.calls=[]
    def wheel(self,n='torch',v='2.5',tag='cp315-cp315-ios_16_0_arm64_iphoneos',deps=(),extra=(),actual_deps=None):
        name=n.replace('-','_');fn=f'{name}-{v}-{tag}.whl';p=self.root/fn;pure='none-any' in tag
        image=struct.pack('<8I',0xfeedfacf,0x100000c,0,6,1,24,0,0)+struct.pack('<6I',0x32,24,2,0x100000,0x100000,0)
        with zipfile.ZipFile(p,'w') as z:
            z.writestr(name+'/__init__.py','pass')
            if not pure:z.writestr(name+'/_C.cpython-315-ios.so',image)
            z.writestr(f'{name}-{v}.dist-info/METADATA',f'Name: {n}\nVersion: {v}\n'+''.join('Requires-Dist: '+x+'\n' for x in (deps if actual_deps is None else actual_deps)))
            z.writestr(f'{name}-{v}.dist-info/WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: {str(pure).lower()}\nTag: {tag}\n')
            for x,data in extra:z.writestr(x,data)
        w=dict(filename=fn,size=p.stat().st_size,digests={'sha256':legacy.digest(p)},url='https://files.pythonhosted.org/packages/test/'+fn,packagetype='bdist_wheel',requires_python='',yanked=False)
        self.paths[fn]=p;self.db.setdefault(n,{})[v]=dict(info=dict(name=n,version=v,requires_dist=list(deps)),urls=[w]);return w
    def fetch(self,n,v=None):
        self.calls.append((n,v));r=self.db.get(n,{})
        return r[v] if v else dict(info={'name':n},releases={k:x['urls'] for k,x in r.items()})
    def plan(self):return a.resolve(ASSETS,self.fetch)
    def acquire(self,w,folder):
        p=folder/w['filename']
        if not p.exists():shutil.copyfile(self.paths[w['filename']],p)
        return p
    def stage_plan(self,plan=None):return a.stage_closure(self.stage,plan or self.plan(),self.cache,ASSETS,acquire=self.acquire,symbol_check=lambda *_:None)
    def test_real_staging(self):
        self.wheel(deps=['helper>=1; sys_platform == "ios"','desktop; sys_platform == "linux"']);self.wheel('helper','1.0','py3-none-any')
        r=self.stage_plan();self.assertFalse(r['runtime_ready']);self.assertFalse(r['signed']);self.assertEqual(len(r['wheels']),2);self.assertTrue((self.std/'helper/__init__.py').is_file());self.assertTrue((self.std/'keep.py').is_file());self.assertTrue((self.stage/'Frameworks/torch._C.framework/torch._C').is_file());self.assertNotIn(('desktop',None),self.calls)
    def test_platform_reject(self):
        for i,tag in enumerate(['cp315-cp315-ios_16_0_arm64_iphonesimulator','cp315-cp315-macosx_14_0_arm64','py3-none-any','cp314-cp314-ios_16_0_arm64_iphoneos','cp315-cp315-ios_17_0_arm64_iphoneos']):self.wheel(v=f'2.{i}',tag=tag)
        with self.assertRaisesRegex(a.Unavailable,'No compatible'):self.plan()
    def test_backtrack(self):
        self.wheel(v='2.6',deps=['missing']);self.wheel(v='2.5',deps=['helper==1.0']);self.wheel('helper','1.0','py3-none-any');self.assertEqual(next(w['version'] for w in self.plan()['wheels'] if w['name']=='torch'),'2.5')
    def test_missing_dep(self):
        self.wheel(deps=['missing']);
        with self.assertRaises(ValueError):self.plan()
    def test_metadata_mismatch_preserves_stage(self):
        self.wheel(deps=['helper'],actual_deps=['other']);self.wheel('helper','1.0','py3-none-any')
        with self.assertRaisesRegex(ValueError,'metadata mismatch'):self.stage_plan()
        self.assertEqual(list(self.std.iterdir()),[self.std/'keep.py']);self.assertFalse(list((self.stage/'Frameworks').iterdir()))
    def test_pure_hidden_binary(self):
        self.wheel(deps=['helper']);self.wheel('helper','1.0','py3-none-any',extra=[('helper/evil.so',b'not pure')]);
        with self.assertRaisesRegex(ValueError,'native extension in pure'):self.stage_plan()
        self.assertFalse((self.std/'helper').exists())
    def test_malformed_native_support_dylib_rejected(self):
        self.wheel(extra=[('torch/lib/libtorch_cpu.dylib',b'unsupported')]);
        with self.assertRaisesRegex(ValueError,'Unsupported Mach-O|unsupported'):self.stage_plan()
        self.assertFalse((self.std/'torch').exists())
    def test_unresolved_native_dependency(self):
        self.wheel()
        with patch.object(native.ditto,'verify_bundle',return_value={'native_images':{'torch':{'dependencies':['@rpath/libtorch_cpu.dylib']}}}):
            with self.assertRaisesRegex(ValueError,'unresolved'):self.stage_plan()
        self.assertFalse((self.std/'torch').exists())
    def test_tampered_plan(self):
        self.wheel();p=self.plan();p['wheels'][0]['sha256']='0'*64
        with self.assertRaisesRegex(ValueError,'identity mismatch'):self.stage_plan(p)
    def test_cache_hash(self):
        self.wheel();p=self.plan();w=p['wheels'][0];folder=self.cache/w['sha256'];folder.mkdir(parents=True);(folder/w['filename']).write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash mismatch'):self.stage_plan(p)
        self.assertFalse((self.std/'torch').exists())
    def test_modes(self):
        ctx=SimpleNamespace(source=ROOT)
        with patch.dict(os.environ,{a.MODE:'0','AVS_NEXT_IOS_NATIVE_LOCK496':''}),patch.object(a,'resolve') as r:self.assertFalse(a.prepare(ctx,self.stage)['packaged']);r.assert_not_called()
        with patch.dict(os.environ,{a.MODE:'auto','AVS_NEXT_IOS_NATIVE_LOCK496':''}),patch.object(a,'resolve',side_effect=a.Unavailable('missing')):self.assertFalse(a.prepare(ctx,self.stage)['packaged'])
        with patch.dict(os.environ,{a.MODE:'1','AVS_NEXT_IOS_NATIVE_LOCK496':''}),patch.object(a,'resolve',side_effect=a.Unavailable('missing')):
            with self.assertRaisesRegex(RuntimeError,'required'):a.prepare(ctx,self.stage)
        with patch.dict(os.environ,{a.MODE:'auto','AVS_NEXT_IOS_NATIVE_LOCK496':'/explicit'}),patch.object(a,'resolve') as r:self.assertIn('explicit',a.prepare(ctx,self.stage)['reason']);r.assert_not_called()
    def test_manager_cache_and_wiring(self):
        h=self.root/'AVS';(h/'UniversalManager').mkdir(parents=True);s=h/'AVS-Next-Releases/Build-x/ios/Source';s.mkdir(parents=True);self.assertEqual(a.cache_root(s),h/'UniversalManager/Toolchains/Next/iOSTorch503')
        self.assertIn('torch_acquire503.prepare(ctx,stage)',(ROOT/'Adapters/iOS/python_build264.py').read_text());self.assertIn("get('torch503')",(ROOT/'Tools/build.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
