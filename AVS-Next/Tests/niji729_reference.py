"""Coverage algebra, staging with a synthetic Runner, and source contracts.
No Flutter, Rust, WGSL compiler or Apple SDK is invoked."""
import unittest,random,sys,tempfile,plistlib,struct,re,os
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import build
class Tests(unittest.TestCase):
    def test_binary_mask_partition(self):
        rng=random.Random(729);pixels=0
        def coverage(links):
            value=0 if any(mode==0 for mode,_ in links) else 1
            for mode,fragments in links:
                for visible in fragments:
                    if visible:value=int(mode==0)
            return value
        for _ in range(4096):
            links=[(rng.randrange(2),[rng.randrange(2) for _ in range(rng.randrange(50))]) for _ in range(rng.randrange(1,20))]
            chunks=[]
            for mode,fragments in links:
                n=rng.randrange(1,10)
                chunks.extend((mode,fragments[i:i+n]) for i in range(0,len(fragments),n)) if fragments else chunks.append((mode,[]))
            self.assertEqual(coverage(links),coverage(chunks));pixels+=1
        print('binary coverage cases',pixels)
    def test_storage_layout(self):
        shader=(ROOT/'Core/avs_core/src/gpu_puppet653.wgsl').read_text()
        layout=shader.split('struct Affine659 {',1)[1].split('};',1)[0]
        self.assertEqual(sum(map(int,re.findall(r'array<vec4<f32>,(\d+)>',layout)))+6,212)
        self.assertEqual(len(struct.pack('<848I',*range(848))),3392)
        rust=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text()
        for token in ['max_storage_buffers_per_shader_stage>1','max_storage_buffers_per_shader_stage>2','var<storage,read> affine659:','pop_error_scope()).is_none()','Self::new_layout729(device,false)','wgpu::BufferUsages::STORAGE']:
            self.assertIn(token,rust)
    def test_apple_stage(self):
        def runner(*args,cwd):
            app=Path(args[-1]);target=next(x.split('=')[1] for x in args if str(x).startswith('--platforms='));p=app/target/'Runner';p.mkdir(parents=True)
            (p/'Info.plist').write_bytes(plistlib.dumps({}))
            if target=='macos':
                for name in ('DebugProfile.entitlements','Release.entitlements'):(p/name).write_bytes(plistlib.dumps({}))
        with tempfile.TemporaryDirectory() as t,patch.object(build,'executable',return_value='mock-flutter'),patch.object(build,'run',side_effect=runner),patch.dict(os.environ,{'AVS_NEXT_NIJI_IOS705':'1'}):
            for target in ('ios','macos'):
                dest=Path(t)/target;record=build.stage_apple_cross729(target,dest)
                self.assertEqual(record['status'],'runner-and-source-staged-not-built');self.assertFalse(record['signed']);self.assertFalse(record['runtimeVerified'])
                self.assertEqual(record['trackerStaged'],target=='ios')
                self.assertTrue((dest/'Core').is_dir());self.assertTrue((dest/'avs_native').is_dir());self.assertTrue((dest/'TargetAdapter').is_dir())
                self.assertTrue(plistlib.loads((dest/'app'/target/'Runner/Info.plist').read_bytes())['NSCameraUsageDescription'])
                if target=='ios':self.assertEqual((dest/'avs_niji_ios705/avs_niji705_face_landmarker.task').stat().st_size,3758596)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';dock=(lib/'puppet_docks.dart').read_text();mesh=(lib/'puppet_mesh653.dart').read_text();physics=(lib/'puppet_path_physics690.dart').read_text()
        for s in ['draftPose(points,defining);save','display729=widget.preview729','onPanCancel','Select child mesh (Alt)','initialSelection729:']:self.assertIn(s,dock)
        for s in ['spareMask729','32-reserved729','solid:solid','coverage-batches729','PuppetComposite615.links(p.raw).isEmpty']:self.assertIn(s,mesh)
        for s in ['final before=checkpoint()','restore(before);rethrow','guard729(torque)','guardVector729(positions[i])']:self.assertIn(s,physics)
if __name__=='__main__':unittest.main(verbosity=2)
