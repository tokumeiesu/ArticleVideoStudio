#!/usr/bin/env python3
"""Reference checks for shared physics state slots and Niji mesh transforms 743."""
from pathlib import Path
import math

ROOT = Path(__file__).resolve().parents[1]
STATE = (ROOT / "Core/avs_core/src/gpu_physics_state743.rs").read_text()
PATH = (ROOT / "Core/avs_core/src/gpu_path_physics741.rs").read_text()
CONNECTED = (ROOT / "Core/avs_core/src/gpu_physics742.rs").read_text()
GPU = (ROOT / "Core/avs_core/src/gpu.rs").read_text()
LIB = (ROOT / "Core/avs_core/src/lib.rs").read_text()
MESH = (ROOT / "Flutter/lib/puppet_mesh610.dart").read_text()
HELPER = (ROOT / "Flutter/lib/puppet_mesh_transform743.dart").read_text()
DOCKS = (ROOT / "Flutter/lib/puppet_docks.dart").read_text()
DART_TEST = (ROOT / "Flutter/test/mesh_transform743_test.dart").read_text()


def assign(pool, clock, tokens):
    if not tokens or len(tokens) > 32 or 0 in tokens or len(set(tokens)) != len(tokens):
        raise ValueError("invalid token batch")
    active = set(tokens)
    result = []
    for token in tokens:
        clock += 1
        if token in pool:
            slot, _ = pool[token]
            fresh = False
        else:
            used = {value[0] for value in pool.values()}
            free = next((i for i in range(32) if i not in used), None)
            if free is None:
                candidates = [(last, old, slot) for old, (slot, last) in pool.items() if old not in active]
                if not candidates:
                    raise ValueError("no safe slot")
                _, old, free = min(candidates)
                del pool[old]
            slot, fresh = free, True
        pool[token] = (slot, clock)
        result.append((slot, fresh))
    return result, clock


def rotate(points, pivot, angle):
    c, s = math.cos(angle), math.sin(angle)
    return {i: (pivot[0] + c*(x-pivot[0]) - s*(y-pivot[1]),
                pivot[1] + s*(x-pivot[0]) + c*(y-pivot[1]))
            for i, (x, y) in points.items()}


def scale(points, pivot, sx, sy):
    if not (.01 <= sx <= 100 and .01 <= sy <= 100):
        raise ValueError("scale bounds")
    return {i: (pivot[0] + (x-pivot[0])*sx, pivot[1] + (y-pivot[1])*sy)
            for i, (x, y) in points.items()}


def main():
    assert "pub(crate) struct PersistentPhysicsState743" in STATE
    assert "PhysicsStateDomain743::Connected" in STATE
    assert "PhysicsStateDomain743::Path" in STATE
    assert "state_slots.assign" in PATH and "state_slots.assign" in CONNECTED
    assert "physics_state_slots743" in GPU and "mod gpu_physics_state743;" in LIB
    assert "state_slots.invalidate_many" in PATH and "state_slots.invalidate_many" in CONNECTED
    assert "state_slots.invalidate_all(crate::gpu_physics_state743::PhysicsStateDomain743::Connected)" in GPU
    assert "state_slots.invalidate_all(crate::gpu_physics_state743::PhysicsStateDomain743::Path)" in GPU
    assert "crate::gpu_physics_state743::MAX_PHYSICS_SLOTS743" in PATH
    assert "crate::gpu_physics_state743::MAX_PHYSICS_SLOTS743" in CONNECTED

    connected, path = {}, {}
    a, clock = assign(connected, 0, [11, 12, 13])
    b, _ = assign(path, 0, [11, 12, 13])
    assert [x[0] for x in a] == [x[0] for x in b]
    assert all(x[1] for x in a+b)
    a2, clock = assign(connected, clock, [13, 11, 12])
    assert [x[0] for x in a2] == [a[2][0], a[0][0], a[1][0]]
    assert all(not x[1] for x in a2)
    # Filling the pool and replacing it may evict only inactive tokens.
    full, clock = assign(path, 0, list(range(1, 33)))
    replacement, clock = assign(path, clock, [1000])
    assert replacement[0][1]
    retained, clock = assign(path, clock, list(range(2, 33)))
    assert all(not fresh for _, fresh in retained)

    source = {0: (1.0, 0.0), 1: (-1.0, 0.0), 2: (0.0, 0.0)}
    rotated = rotate(source, (0.0, 0.0), math.pi/2)
    assert abs(rotated[0][0]) < 1e-9 and abs(rotated[0][1]-1) < 1e-9
    assert abs(rotated[1][0]) < 1e-9 and abs(rotated[1][1]+1) < 1e-9
    scaled = scale({0: (1, 2), 1: (3, 4)}, (1, 2), 2, .5)
    assert scaled[0] == (1, 2) and scaled[1] == (5, 3)
    try:
        scale(source, (0, 0), 0, 1)
        raise AssertionError("invalid scale accepted")
    except ValueError:
        pass

    assert "MeshTool610.rotate" in MESH and "MeshTool610.scale" in MESH
    assert "PuppetMeshTransform743.rotateDeltas" in MESH
    assert "PuppetMeshTransform743.scaleDeltas" in MESH
    assert "Pivot: 重心" in MESH and "this.pivot" in MESH
    assert "onTransform:transformGroup743" in DOCKS
    assert "key.write(doc,part.index,xy)" in DOCKS
    assert "mesh_transform743_test.dart" in DART_TEST or "scale preserves the pivot" in DART_TEST
    print("PASS niji743 shared Path/Connected state domains, LRU lifecycle, mesh rotate/scale and key/base commit")


if __name__ == "__main__":
    main()
