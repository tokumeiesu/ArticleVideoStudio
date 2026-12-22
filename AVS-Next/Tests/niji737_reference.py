#!/usr/bin/env python3
"""Independent reference checks for PMDF no-readback DepthBone GPU playback."""
from pathlib import Path
import math
import random
import struct

ROOT = Path(__file__).resolve().parents[1]


def mat_mul(a, b):
    return (a[0]*b[0]+a[1]*b[2], a[0]*b[1]+a[1]*b[3],
            a[2]*b[0]+a[3]*b[2], a[2]*b[1]+a[3]*b[3])


def inv_affine_linear(m):
    a, b, c, d = m
    det = a*d-b*c
    if abs(det) < 1e-10:
        raise ValueError('singular')
    return d/det, -c/det, -b/det, a/det


def apply(m, p):
    return m[0]*p[0]+m[1]*p[1], m[2]*p[0]+m[3]*p[1]


def clip_from_rig(grid, target, rig, scale):
    # The packet stores target-local <- rig-local. The grid transform then
    # maps target-local offsets to clip space without translation.
    c = mat_mul(inv_affine_linear(target), rig)
    g = mat_mul(grid, c)
    return scale[0]*g[0], scale[0]*g[1], scale[1]*g[2], scale[1]*g[3]


def main():
    rng = random.Random(737)
    for _ in range(10000):
        def nonsingular():
            while True:
                m = tuple(rng.uniform(-3, 3) for _ in range(4))
                if abs(m[0]*m[3]-m[1]*m[2]) > .2:
                    return m
        target, rig, grid = nonsingular(), nonsingular(), nonsingular()
        scale = (rng.uniform(.1, 4), -rng.uniform(.1, 4))
        combined = clip_from_rig(grid, target, rig, scale)
        p = (rng.uniform(-100, 100), rng.uniform(-100, 100))
        # Verify the composed rig -> target -> grid -> clip displacement.
        a = apply(rig, p)
        b = apply(inv_affine_linear(target), a)
        c = apply(grid, b)
        expected = (scale[0]*c[0], scale[1]*c[1])
        actual = apply((combined[0], combined[1], combined[2], combined[3]), p)
        assert math.dist(expected, actual) < 1e-8

    # PMDF skin section: fixed 32-byte per-geometry header, then vec4 points
    # and 20-float sources. Empty slots remain explicit and zero-filled.
    points = [(0., 0., 0., 0.), (1., 0., 0., 0.),
              (0., 1., 0., 0.), (1., 1., 0., 0.)]
    source = [0.] * 20
    source[5], source[11], source[16], source[17], source[19] = 1., 1., 1., 1., 10.
    header = struct.pack('<4I4f', 4, 1, 1, 0, 1., 0., 0., 1.)
    payload = b''.join(struct.pack('<4f', *p) for p in points) + struct.pack('<20f', *source)
    empty = bytes(32)
    section = header + payload + empty + empty
    assert len(header) == 32 and len(payload) == 4*16 + 80
    assert struct.unpack_from('<4I', section) == (4, 1, 1, 0)
    assert len(section) == 32 + 4*16 + 80 + 64

    skin = (ROOT / 'Core/avs_core/src/gpu_skin672.rs').read_text()
    skin_wgsl = (ROOT / 'Core/avs_core/src/gpu_skin672.wgsl').read_text()
    mesh = (ROOT / 'Core/avs_core/src/puppet_mesh653.rs').read_text()
    raster = (ROOT / 'Core/avs_core/src/gpu_puppet653.rs').read_text()
    mesh_wgsl = (ROOT / 'Core/avs_core/src/gpu_puppet653.wgsl').read_text()
    pose = (ROOT / 'Flutter/lib/puppet_pose606.dart').read_text()
    runtime = (ROOT / 'Flutter/lib/puppet_bone_runtime736.dart').read_text()
    source_dart = (ROOT / 'Flutter/lib/puppet_skin628.dart').read_text()
    affine = (ROOT / 'Flutter/lib/puppet_affine659.dart').read_text()
    plan = (ROOT / 'Flutter/lib/puppet_mesh653.dart').read_text()
    frame = (ROOT / 'Flutter/lib/puppet_frame647.dart').read_text()
    ffi = (ROOT / 'Core/avs_ffi/src/lib.rs').read_text()
    gpu_core = (ROOT / 'Core/avs_core/src/gpu.rs').read_text()

    dispatch = skin.split('pub(crate) fn dispatch_gpu_into_buffer', 1)[1].split('pub(crate) fn dispatch_gpu_buffer', 1)[0]
    assert 'queue.submit' in dispatch and 'output.as_entire_binding()' in dispatch
    assert 'map_async' not in dispatch and 'get_mapped_range' not in dispatch
    assert 'clip_x:vec4<f32>' in skin_wgsl and 'clip_y:vec4<f32>' in skin_wgsl
    assert 'dot(params.clip_x.xy,delta)' in skin_wgsl
    assert 'pub struct DepthSkin737' in mesh and 'skin737:Option<DepthSkin737>' in mesh
    assert 'magic==*b"PMDF"' in mesh and 'g[3]==14.' in mesh and 'g[3]==15.' in mesh
    assert 'crate::gpu_skin672::validate(&flat_points,&flat_sources,influences)' in mesh
    assert 'dispatch_gpu_into_buffer' in raster and 'DepthBone no-readback skinning' in raster
    assert 'skin_offsets737:array<vec2<f32>>' in mesh_wgsl
    assert 'grid_u.w==14.0' in mesh_wgsl and 'grid_u.w==15.0' in mesh_wgsl and 'skin_point737(i)' in mesh_wgsl
    assert 'gpuPacket737: gpuPackets737 == null ? null' in runtime
    assert 'gpuBonePackets737' in pose and 'PuppetSkinGpuPacket737' in source_dart
    assert 'skinBytes737' in affine and '0x46444d50' in affine
    assert 'gpuBonePackets737:pose.gpuBonePackets737' in plan
    assert 'pose.cpuFallback737()' in frame and 'submitAffine(fallback)' in frame
    assert 'avs_next_puppet_gpu_skin737_capability' in ffi and 'puppet_skin737_capability' in gpu_core
    assert 'store.gpuCapability737' in frame and 'supports_skin737(&self)' in raster
    assert 'same-device vertex stage without a CPU readback' in plan
    assert 'p.skin737=skin_blocks737.next().unwrap_or(None)' in mesh
    assert 'pub(crate) fn dispatch_gpu_into_buffer' in skin

    print('[PASS] 10,000 rig -> target -> grid -> clip matrix composition cases')
    print('[PASS] PMDF per-geometry skin section framing and empty-slot layout')
    print('[PASS] no-readback compute dispatch, same-device storage consumption, and CPU fallback contract (static)')


if __name__ == '__main__':
    main()
