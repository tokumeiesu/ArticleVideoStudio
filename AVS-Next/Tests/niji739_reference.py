#!/usr/bin/env python3
import json,pathlib,tomllib
R=pathlib.Path(__file__).resolve().parents[1]
core=(R/'Core/avs_core/src/gpu_physics639.rs').read_text();shader=(R/'Core/avs_core/src/gpu_physics639.wgsl').read_text();gpu=(R/'Core/avs_core/src/gpu.rs').read_text();ffi=(R/'Core/avs_ffi/src/lib.rs').read_text();dart=(R/'Flutter/lib/puppet_physics639.dart').read_text();bridge=(R/'Flutter/lib/puppet_physics_gpu639.dart').read_text();
bc=(R/'Core/avs_core/src/inp2_bc7.rs').read_text();bcffi=ffi;bcui=(R/'Flutter/lib/inp2_bc7_preview739.dart').read_text();docks=(R/'Flutter/lib/puppet_docks.dart').read_text();timeline=(R/'Flutter/lib/puppet_timeline642.dart').read_text();frame=(R/'Flutter/lib/puppet_frame647.dart').read_text()
assert 'bcdec_rs = "=0.2.1"' in (R/'Core/Cargo.toml').read_text() and 'bcdec_rs.workspace = true' in (R/'Core/avs_core/Cargo.toml').read_text()
assert all(x in bc for x in ('DX10','dxgi!=98&&dxgi!=99','MAX_DIMENSION:u32=4096','bcdec_rs::bc7','top_level_bytes','decode_dds739'))
assert 'avs_next_inp2_bc7_decode' in bcffi and 'decodeForIsolate' in bcui and 'textureFormats[index]==2' in docks
header=(R/'Adapters/Apple/avs_native/include/avs_ffi.h').read_text();assert 'avs_next_inp2_bc7_decode' in header and 'avs_next_physics_batch639' in header and (R/'Docs/third-party/bcdec-rs-LICENSE.txt').is_file()
assert 'DXGI format is not BC7' in bc and 'dimensions changed between inspect and decode' in bc
assert all(x in core for x in ('PhysicsSolver639','dispatch_workgroups','map_async','MAX_DRIVERS:usize=32'))
assert all(x in shader for x in ('pendulum_rk4','spring_rk4','@compute @workgroup_size(32)','drivers[i]=d'))
assert 'pub fn physics_batch639' in gpu and 'avs_next_physics_batch639' in ffi
assert 'PuppetPhysicsGpu742.step' in dart and 'allowGpuPhysics639&&candidates.isNotEmpty' in dart and 'PuppetPhysicsGpu639.step' not in dart
assert 'this.allowGpuPhysics639=false' in timeline and 'allowGpuPhysics639:true' in frame
assert (R/'Flutter/test/inp2_bc7_preview739_test.dart').is_file() and (R/'Flutter/test/puppet_physics_gpu639_test.dart').is_file()
release=json.loads((R/'NEXT-RELEASE.json').read_text());assert release['versionCode']>=739 and release['runtimeVerified'] is False and release['cumulativeBaseVersionCode']==730
print('[PASS] Connected Physics GPU batch, CPU fallback, BC7 DX10-DDS preview, bounded FFI and release contract (static)')
