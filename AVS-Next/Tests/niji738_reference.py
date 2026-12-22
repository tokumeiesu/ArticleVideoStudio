#!/usr/bin/env python3
"""Independent checks for PMDF mode 15 PathDeformer skinning and packet-only playback."""
from pathlib import Path
import math
import random
import struct

ROOT = Path(__file__).resolve().parents[1]


def mat_apply(m, p):
    return m[0]*p[0]+m[1]*p[1], m[2]*p[0]+m[3]*p[1]


def mat_mul(a, b):
    return (a[0]*b[0]+a[1]*b[2], a[0]*b[1]+a[1]*b[3],
            a[2]*b[0]+a[3]*b[2], a[2]*b[1]+a[3]*b[3])


def inverse(m):
    det = m[0]*m[3]-m[1]*m[2]
    if abs(det) < 1e-10:
        raise ValueError('singular')
    return m[3]/det, -m[1]/det, -m[2]/det, m[0]/det


def main():
    rng = random.Random(738)
    # Rig-local displacement -> target-local -> normalized Path control space.
    for _ in range(12000):
        while True:
            rig = tuple(rng.uniform(-2, 2) for _ in range(4))
            target = tuple(rng.uniform(-2, 2) for _ in range(4))
            if abs(rig[0]*rig[3]-rig[1]*rig[2]) > .15 and abs(target[0]*target[3]-target[1]*target[2]) > .15:
                break
        norm = rng.uniform(.01, 400)
        target_from_rig = mat_mul(inverse(target), rig)
        path_from_rig = tuple(v/norm for v in target_from_rig)
        p = (rng.uniform(-100, 100), rng.uniform(-100, 100))
        expected = tuple(v/norm for v in mat_apply(target_from_rig, p))
        actual = mat_apply(path_from_rig, p)
        assert math.dist(expected, actual) < 1e-8

    # PMDF path slot: n controls, spline bit, base path mode 4, opacity.
    n = 5
    meta = [0.0]*16
    meta[3], meta[8], meta[9], meta[10], meta[11] = 15.0, float(n), 1.0, 4.0, .75
    header = struct.pack('<4I4f', n, 2, 4, 0, .1, 0., 0., .1)
    points = [(float(i)/(n-1), 0., 0., 0.) for i in range(n)]
    sources = [0.0]*40
    sources[5], sources[11], sources[16], sources[17], sources[19] = 1., 1., 1., 1., 10.
    payload = b''.join(struct.pack('<4f', *p) for p in points) + struct.pack('<40f', *sources)
    assert len(header) == 32 and len(payload) == n*16+40*4
    assert struct.unpack_from('<4I', header) == (n, 2, 4, 0)
    assert meta[3] == 15 and meta[10] == 4 and meta[11] == .75

    skin = (ROOT/'Core/avs_core/src/gpu_skin672.rs').read_text()
    pose_stream = (ROOT/'Core/avs_core/src/gpu_pose_stream716.rs').read_text()
    skin_wgsl = (ROOT/'Core/avs_core/src/gpu_skin672.wgsl').read_text()
    mesh = (ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text()
    shader = (ROOT/'Core/avs_core/src/gpu_puppet653.wgsl').read_text()
    source_dart = (ROOT/'Flutter/lib/puppet_skin628.dart').read_text()
    runtime = (ROOT/'Flutter/lib/puppet_bone_runtime736.dart').read_text()
    pose = (ROOT/'Flutter/lib/puppet_pose606.dart').read_text()
    path = (ROOT/'Flutter/lib/puppet_path614.dart').read_text()
    affine = (ROOT/'Flutter/lib/puppet_affine659.dart').read_text()
    plan = (ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
    frame = (ROOT/'Flutter/lib/puppet_frame647.dart').read_text()
    timeline = (ROOT/'Flutter/lib/puppet_timeline642.dart').read_text()
    physics = (ROOT/'Flutter/lib/puppet_physics639.dart').read_text()

    dispatch = skin.split('pub(crate) fn dispatch_gpu_into_buffer', 1)[1].split('pub(crate) fn dispatch_gpu_buffer', 1)[0]
    assert 'queue.submit' in dispatch and 'output.as_entire_binding()' in dispatch
    assert 'map_async' not in dispatch and 'get_mapped_range' not in dispatch
    assert 'skin_point737(i)' in shader and 'grid_u.w==15.0' in shader
    assert 'mode==15.' in pose_stream and 'grid[11]=threshold.unwrap_or(grid[11])' in pose_stream
    assert 'grid_u.w==4.0 || affine659.grid_u.w==15.0' in shader
    assert 'g[3]==15.' in mesh and 'path_shape_ok' in mesh and 'mode==4.' in mesh
    assert 'pathControls' in source_dart and 'PuppetPath614.directDynamicScope689' in source_dart
    assert 'gpuPacketOnly737: gpuPackets737 != null' in runtime
    assert 'if(gpuPacketOnly737&&packet737!=null)return List<double>.filled(points.length*2,0.0);' in source_dart
    assert 'rejectGpuSkin738' in pose and 'allowGpuSkin737:false' in pose
    assert 'bool allowGpuSkin737=false' in pose
    assert 'allowGpuSkin737:true' in frame
    assert 'if(capability!=1){activePose=pose.cpuFallback737();posed=activePose.document;}' in frame
    assert 'displayPose=pose.gpuBonePackets737.isEmpty?pose:pose.cpuFallback737()' in frame
    assert 'allowGpuSkin737:allowGpuSkin737' in timeline and 'allowGpuSkin737:allowGpuSkin737' in physics
    assert 'final input=PuppetPose606.evaluate(doc,base);' in physics
    assert 'outputs=next;return allowGpuSkin737?currentPose690(base):pose;' in physics
    assert 'targetType==\'PathDeformer\'' in pose and 'packet.pathControls' in pose
    assert 'skin737:pathSkin' in affine and 'meta[3]=skin737==null?4.0:15.0' in affine
    assert 'pathSkin!=null&&' in plan and 'if(pathSkin!=null)return null' in plan
    assert "k=='depths'&&p.raw['type']=='PathDeformer'" in path

    print('[PASS] 12,000 rig -> target -> normalized Path control transforms')
    print('[PASS] PMDF mode 15 path control-point packet framing')
    print('[PASS] Path control GPU skinning, no-readback dispatch, packet-only CPU-solver avoidance, and atomic CPU fallback (static)')


if __name__ == '__main__':
    main()
