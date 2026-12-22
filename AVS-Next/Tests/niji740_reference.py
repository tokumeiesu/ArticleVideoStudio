#!/usr/bin/env python3
"""Source/contract checks for 00.740 PathDeformer GPU physics batching."""
import json, pathlib, re
R = pathlib.Path(__file__).resolve().parents[1]
core = (R/'Core/avs_core/src/gpu_path_physics740.rs').read_text()
shader = (R/'Core/avs_core/src/gpu_path_physics740.wgsl').read_text()
gpu = (R/'Core/avs_core/src/gpu.rs').read_text()
ffi = (R/'Core/avs_ffi/src/lib.rs').read_text()
header = (R/'Adapters/Apple/avs_native/include/avs_ffi.h').read_text()
path = (R/'Flutter/lib/puppet_path_physics_gpu740.dart').read_text()
bridge = (R/'Flutter/lib/puppet_path_physics_gpu740_bridge.dart').read_text()
session = (R/'Flutter/lib/puppet_physics639.dart').read_text()
test = (R/'Flutter/test/puppet_path_physics_gpu740_test.dart').read_text()
assert 'INPUT_FLOATS: usize = 128' in core and 'OUTPUT_FLOATS: usize = 64' in core
assert 'row[120..128].iter().any' in core and 'Path Physics GPU vector diverged' in core
assert 'MAX_DRIVERS: usize = 32' in core and 'pub(crate) fn validate' in core
assert all(x in core for x in ('PathPhysicsSolver740','map_async','dispatch_workgroups','Path Physics GPU output invalid'))
assert all(x in shader for x in ('spring_force','atan2','point_count - 1u','drivers[driver_index].result','@workgroup_size(32)','select(0.0, dt, previous_valid)'))
assert 'pub fn path_physics_batch740' in gpu and 'path_physics_solver740' in gpu
assert 'avs_next_path_physics_batch740' in ffi and 'avs_next_path_physics_batch740' in header
assert all(x in path for x in ('gpuInput740','applyGpu740','previousRoot','physicsOnly691'))
assert all(x in bridge for x in ('validBatch','_validRow','calloc<Float>(rows.length * 128)','rows.length * 64','avs_next_path_physics_batch740'))
assert 'PuppetPathPhysicsGpu741.step(gpuRows)' in session and 'PuppetPathPhysicsGpu740.step(gpuRows)' not in session
assert 'PuppetPath614.directDynamicScope689' in session
assert 'gpuOffset??cpuOffset??motion.step(part,delta,dt)' in session
assert 'allowGpuPhysics639' in session
assert 'PuppetPathPhysicsGpu740.validBatch' in test
# Verify that the GPU ABI and shader's fixed record lengths remain documented.
release=json.loads((R/'NEXT-RELEASE.json').read_text())
assert release['versionCode']>=742 and release['runtimeVerified'] is False and release['cumulativeBaseVersionCode']==730
print('[PASS] 00.740 compatibility retained; 00.741 persistent GPU state supersedes the full-state readback path')
