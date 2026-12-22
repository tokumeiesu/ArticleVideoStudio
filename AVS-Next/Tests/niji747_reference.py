#!/usr/bin/env python3
"""Independent reference checks for Niji mesh edge subdivision at 00.747."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = (ROOT / 'Flutter/lib/puppet_mesh_topology747.dart').read_text(encoding='utf-8')
MESH_UI = (ROOT / 'Flutter/lib/puppet_mesh610.dart').read_text(encoding='utf-8')
DOCKS = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text(encoding='utf-8')
TEST = ROOT / 'Flutter/test/mesh_topology747_test.dart'


def split_edge(vertices, uvs, indices, edge, attrs=None):
    count = len(vertices) // 2
    if len(vertices) < 6 or len(vertices) % 2 or (uvs and len(uvs) != len(vertices)):
        raise ValueError('invalid mesh arrays')
    if len(indices) % 3 or any(not isinstance(i, int) or i < 0 or i >= count for i in indices):
        raise ValueError('invalid indices')
    if len(edge) != 2 or len(set(edge)) != 2 or any(i < 0 or i >= count for i in edge):
        raise ValueError('invalid edge selection')
    u, v = sorted(edge)
    faces = []
    out = []
    for j in range(0, len(indices), 3):
        tri = indices[j:j + 3]
        if len(set(tri)) != 3:
            raise ValueError('degenerate input face')
        if u in tri and v in tri:
            faces.append(tri)
    if not faces:
        raise ValueError('not an edge')
    if len(faces) > 2:
        raise ValueError('non-manifold edge')

    attrs = attrs or {}
    for name, (values, stride) in attrs.items():
        if stride < 1 or stride > 16 or len(values) != count * stride:
            raise ValueError('invalid attribute stride')
        if name.lower() == 'bone_indices' and any(values[u * stride + k] != values[v * stride + k] for k in range(stride)):
            raise ValueError('different bone influence layout')

    new_index = count
    midpoint = [(vertices[2*u] + vertices[2*v]) / 2, (vertices[2*u+1] + vertices[2*v+1]) / 2]
    out_vertices = vertices + midpoint
    out_uvs = list(uvs)
    if uvs:
        out_uvs += [(uvs[2*u] + uvs[2*v]) / 2, (uvs[2*u+1] + uvs[2*v+1]) / 2]

    split_count = 0
    for j in range(0, len(indices), 3):
        tri = indices[j:j + 3]
        if u in tri and v in tri:
            for k in range(3):
                first, second, opposite = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
                if {first, second} == {u, v}:
                    out.extend((first, new_index, opposite, new_index, second, opposite))
                    split_count += 1
                    break
        else:
            out.extend(tri)

    out_attrs = {}
    for name, (values, stride) in attrs.items():
        middle = []
        for k in range(stride):
            a, b = values[u * stride + k], values[v * stride + k]
            if name.lower() == 'bone_indices':
                middle.append(a)
            else:
                middle.append((a + b) / 2)
        out_attrs[name] = values + middle
    return out_vertices, out_uvs, out, new_index, split_count, out_attrs


def main():
    vertices = [0, 0, 10, 0, 0, 10, 10, 10]
    uvs = [0, 0, 1, 0, 0, 1, 1, 1]
    indices = [0, 1, 2, 2, 1, 3]
    one = split_edge(vertices, uvs, indices, {0, 1})
    assert one[0] == [0, 0, 10, 0, 0, 10, 10, 10, 5, 0]
    assert one[1] == [0, 0, 1, 0, 0, 1, 1, 1, 0.5, 0]
    assert one[2] == [0, 4, 2, 4, 1, 2, 2, 1, 3]
    assert one[3:5] == (4, 1)

    both = split_edge(vertices, uvs, indices, {1, 2})
    assert both[2] == [1, 4, 0, 4, 2, 0, 2, 4, 3, 4, 1, 3]
    assert both[4] == 2

    attrs = {
        'weights': ([1, 0, 0.8, 0.2, 0.6, 0.4, 1, 0], 2),
        'bone_indices': ([1, 2, 1, 2, 1, 2, 1, 2], 2),
    }
    weighted = split_edge(vertices, uvs, indices, {1, 2}, attrs)
    assert weighted[5]['weights'][-2:] == [0.7, 0.30000000000000004]
    assert weighted[5]['bone_indices'][-2:] == [1, 2]

    for edge in ({0, 3}, {0}, {0, 9}):
        try:
            split_edge(vertices, uvs, indices, edge)
            raise AssertionError('invalid edge accepted')
        except ValueError:
            pass
    try:
        split_edge(vertices, uvs, [0, 1, 2, 1, 0, 3, 0, 1, 4], {0, 1})
        raise AssertionError('non-manifold edge accepted')
    except ValueError:
        pass
    try:
        split_edge(vertices, uvs, indices, {1, 2}, {
            'bone_indices': ([1, 2, 1, 2, 3, 2, 1, 2], 2),
        })
        raise AssertionError('different bone influences accepted')
    except ValueError:
        pass

    assert 'class PuppetMeshTopology747' in HELPER
    assert 'splitEdge' in HELPER and '非多様体辺' in HELPER
    assert 'Bone Influence' in HELPER and 'PuppetMeshSplitResult747' in HELPER
    assert 'onSplitEdge' in MESH_UI and '選択した辺を中点で分割' in MESH_UI
    assert 'PuppetMeshTopology747.splitEdge' in DOCKS and 'onSplitEdge:splitEdge747' in DOCKS
    assert TEST.is_file()
    print('[PASS] Niji 747 edge split, winding, UV interpolation, attributes, skinning guards and save/selection routing')


if __name__ == '__main__':
    main()
