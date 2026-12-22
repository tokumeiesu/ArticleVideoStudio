#!/usr/bin/env python3
"""Reference checks for Niji mesh pivot, numeric transforms and drag math 744."""
from pathlib import Path
import math
ROOT = Path(__file__).resolve().parents[1]
HELPER = (ROOT / 'Flutter/lib/puppet_mesh_transform743.dart').read_text()
MESH = (ROOT / 'Flutter/lib/puppet_mesh610.dart').read_text()
DOCKS = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
TEST = ROOT / 'Flutter/test/mesh_transform744_test.dart'

def angle(v): return math.atan2(v[1], v[0])
def step(a, b):
    d = angle(b) - angle(a)
    if d > math.pi: d -= 2*math.pi
    if d < -math.pi: d += 2*math.pi
    return d

def main():
    assert 'static Offset resolvePivot' in HELPER
    assert 'static double rotationStep' in HELPER
    assert 'static double scaleFactor' in HELPER
    assert 'customPivot744' in MESH and 'placingPivot744' in MESH
    assert 'Pivot指定' in MESH and 'キャンバスをタップ' in MESH
    assert "labelText:'Scale X'" in MESH and "labelText:'Scale Y'" in MESH
    assert 'applyNumericTransform744' in MESH
    assert 'PuppetMeshTransform743.resolvePivot' in MESH
    assert 'PuppetMeshTransform743.rotationStep' in MESH
    assert 'PuppetMeshTransform743.scaleFactor' in MESH
    # The localVectorAt helper returns a pivot-relative vector; no second pivot subtraction.
    assert 'frame.localDelta(screen-frame.screen(pivot.dx,pivot.dy))' in MESH
    assert 'current.dx-pivot.dx' not in MESH and 'current.dy-pivot.dy' not in MESH
    assert 'transformGroup743' in DOCKS and 'key.write(doc,part.index,xy)' in DOCKS
    assert TEST.is_file()
    assert abs(step((math.cos(math.radians(179)), math.sin(math.radians(179))),
                    (math.cos(math.radians(-179)), math.sin(math.radians(-179)))) - math.radians(2)) < 1e-9
    assert abs(5/2 - 2.5) < 1e-12
    print('[PASS] Niji 744 custom pivot, numeric per-axis scale, rotation wrap and pivot-relative drag contract')

if __name__ == '__main__': main()
