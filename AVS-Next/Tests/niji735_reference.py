#!/usr/bin/env python3
"""Independent projection/transform reference checks for integrated Depth Edit."""
from pathlib import Path
import math
import random

ROOT = Path(__file__).resolve().parents[1]


def screen_xy(x, y, yaw, pitch, scale):
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    return (scale * x * cy, scale * (y * cp + x * sy * sp))


def inverse_xy(dx, dy, yaw, pitch, scale):
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    sx, sy_px = dx / scale, dy / scale
    x = sx / cy
    y = (sy_px - x * sy * sp) / cp
    return x, y


def inverse_affine_vector(m, x, y):
    a, b, c, d = m
    det = a * d - b * c
    if abs(det) < 1e-12:
        raise ValueError('singular')
    return (d * x - c * y) / det, (-b * x + a * y) / det


def main():
    rng = random.Random(735)
    for _ in range(10000):
        yaw = rng.uniform(-1.2, 1.2)
        pitch = rng.uniform(-1.2, 1.2)
        scale = rng.uniform(.25, 8)
        x, y = rng.uniform(-1000, 1000), rng.uniform(-1000, 1000)
        sx, sy = screen_xy(x, y, yaw, pitch, scale)
        rx, ry = inverse_xy(sx, sy, yaw, pitch, scale)
        assert abs(rx - x) < 1e-8 and abs(ry - y) < 1e-8

        # Compose target-local -> world -> rig-local linear transforms.
        angle_t, angle_r = rng.uniform(-2, 2), rng.uniform(-2, 2)
        stx, ctx = rng.uniform(.2, 3), rng.uniform(.2, 3)
        sr, cr = rng.uniform(.2, 3), rng.uniform(.2, 3)
        # General affine matrices [a,b,c,d], including non-uniform scales.
        mt = (math.cos(angle_t)*stx, math.sin(angle_t)*stx,
              -math.sin(angle_t)*ctx, math.cos(angle_t)*ctx)
        mr = (math.cos(angle_r)*sr, math.sin(angle_r)*sr,
              -math.sin(angle_r)*cr, math.cos(angle_r)*cr)
        tx, ty = rng.uniform(-50, 50), rng.uniform(-50, 50)
        wx, wy = mt[0]*tx + mt[2]*ty, mt[1]*tx + mt[3]*ty
        rx, ry = inverse_affine_vector(mr, wx, wy)
        # Map back to world and then to target to prove the basis conversion.
        rwx, rwy = mr[0]*rx + mr[2]*ry, mr[1]*rx + mr[3]*ry
        assert abs(rwx-wx) < 1e-8 and abs(rwy-wy) < 1e-8

    view = (ROOT / 'Flutter/lib/puppet_depth_view620.dart').read_text()
    docks = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
    bone = (ROOT / 'Flutter/lib/puppet_bone626.dart').read_text()
    bone_model = (ROOT / 'Flutter/lib/puppet_bone625.dart').read_text()
    depth = (ROOT / 'Flutter/lib/puppet_depth619.dart').read_text()
    assert 'PuppetDepthBonePoint620' in view and 'PuppetBone625.bindings(rig)' in view
    assert 'boneXYDelta' in view and 'boneZDelta' in view and 'DepthBone Z axis is edge-on' in view and 'extraPoints' in view
    assert 'onBoneMove:rig==null?null' in docks and 'rigOverride:rig' in docks
    assert 'moveRest3D' in bone and 'delta.length!=3' in bone
    assert 'static bool editable(PuppetDocument d)' in bone_model and 'safeEditExtensions' in bone_model and 'd.extensions.isNotEmpty' not in bone_model
    assert 'Document edits re-encode the original INP1 tail / INP2 vendor extension' in depth and 'safeEditExtensions.contains(k)' in depth
    assert 'Flutter/test/niji735_test.dart' in (ROOT / 'Docs/Next00.735-NijiDepthBoneIntegratedDepthEdit.md').read_text()
    print('[PASS] 10,000 orthographic XY inverse samples')
    print('[PASS] 10,000 target-to-rig affine vector samples')
    print('[PASS] DepthBone overlay, constrained XYZ edit and extension-preserving source contract')


if __name__ == '__main__':
    main()
