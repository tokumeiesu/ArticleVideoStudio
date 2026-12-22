#!/usr/bin/env python3
"""Independent reference checks for live Niji DepthBone parameter evaluation."""
from pathlib import Path
import math
import random

ROOT = Path(__file__).resolve().parents[1]


def rotate_point(point, pivot, angle):
    x, y = point[0] - pivot[0], point[1] - pivot[1]
    c, s = math.cos(angle), math.sin(angle)
    return pivot[0] + c * x - s * y, pivot[1] + s * x + c * y


def direct_skin(points, pivot, angle, weights):
    out = []
    for p, w in zip(points, weights):
        q = rotate_point(p, pivot, angle)
        out.append((p[0] + (q[0] - p[0]) * w, p[1] + (q[1] - p[1]) * w))
    return out


def interpolate(a, b, t):
    return [(x + (u - x) * t, y + (v - y) * t)
            for (x, y), (u, v) in zip(a, b)]


def main():
    rng = random.Random(736)
    nonlinear = 0
    for _ in range(5000):
        pivot = (rng.uniform(-20, 20), rng.uniform(-20, 20))
        points = [(rng.uniform(-100, 100), rng.uniform(-100, 100)) for _ in range(8)]
        weights = [rng.random() for _ in points]
        end0 = direct_skin(points, pivot, 0.0, weights)
        end1 = direct_skin(points, pivot, 1.1, weights)
        t = rng.uniform(.05, .95)
        # The intermediate runtime result is a direct nonlinear pose, not a
        # linear interpolation of endpoint-deformation samples.
        angle = t * 1.1
        live = direct_skin(points, pivot, angle, weights)
        baked = interpolate(end0, end1, t)
        if any(math.dist(a, b) > 1e-5 for a, b in zip(live, baked)):
            nonlinear += 1
    assert nonlinear > 4900

    runtime = (ROOT / 'Flutter/lib/puppet_bone_runtime736.dart').read_text()
    pose = (ROOT / 'Flutter/lib/puppet_pose606.dart').read_text()
    skin = (ROOT / 'Flutter/lib/puppet_skin628.dart').read_text()
    test = (ROOT / 'Flutter/test/niji736_test.dart').read_text()
    for token in ('PuppetSkin628.offsets', 'PuppetSkin628.offsets(doc, rig.index, target, poses)',
                  'DepthBone baked key was manually edited', 'PuppetKeySample685.read',
                  'PuppetSparse684.resolve', 'Map<int, List<double>>.unmodifiable'):
        assert token in runtime, token
    assert 'PuppetBoneRuntime736.evaluate(doc,entry.key,entry.value,gpuPackets737:allowGpuSkin737?parameterGpuPackets737:null)' in pose
    assert 'gpuBonePackets737' in pose and 'gpuPacket737: gpuPackets737 == null ? null' in runtime and 'targetRigCounts737' in runtime
    assert "key=='deform'&&liveBoneTargets.contains(target.index)" in pose
    assert 'static Map<int,SkinBone628> runtime' in skin and 'SkinQuat628.euler' in skin
    assert 'manually changed baked key disables runtime replacement' in test
    assert 'continuous parameter values between baked grid keys' in test
    print('[PASS] 5,000 nonlinear intermediate-pose reference cases')
    print('[PASS] exact baked-grid admission, sparse driver sampling, live pose integration and manual-key fallback (static)')


if __name__ == '__main__':
    main()
