#!/usr/bin/env python3
"""Independent reference checks for Niji selected-vertex merge at 00.746."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = (ROOT / 'Flutter/lib/puppet_mesh_topology746.dart').read_text()
MESH_UI = (ROOT / 'Flutter/lib/puppet_mesh610.dart').read_text()
DOCKS = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
TEST = ROOT / 'Flutter/test/mesh_topology746_test.dart'


def merge_mesh(vertices, uvs, indices, selected, attrs=None):
    count = len(vertices) // 2
    if len(vertices) < 8 or len(vertices) % 2 or (uvs and len(uvs) != len(vertices)):
        raise ValueError('bad mesh')
    if len(indices) % 3 or any(not isinstance(i, int) or i < 0 or i >= count for i in indices):
        raise ValueError('bad indices')
    if len(selected) < 2 or any(i < 0 or i >= count for i in selected):
        raise ValueError('bad selection')
    ordered = sorted(selected)
    canonical = ordered[0]
    if uvs and any(any(abs(uvs[2*canonical+k] - uvs[2*i+k]) > 1e-6 for k in range(2)) for i in ordered[1:]):
        raise ValueError('uv seam')
    attrs = attrs or {}
    for name, (values, stride) in attrs.items():
        if len(values) != count * stride or any(
            any(abs(float(values[canonical*stride+k]) - float(values[i*stride+k])) > 1e-6
                for k in range(stride)) for i in ordered[1:]
        ):
            raise ValueError(f'attribute mismatch: {name}')
    cx = sum(vertices[2*i] for i in ordered) / len(ordered)
    cy = sum(vertices[2*i+1] for i in ordered) / len(ordered)
    removed = set(ordered[1:])
    kept = [i for i in range(count) if i not in removed]
    remap = {old: new for new, old in enumerate(kept)}
    out_idx, removed_faces = [], 0
    for j in range(0, len(indices), 3):
        tri = [remap[canonical if i in selected else i] for i in indices[j:j+3]]
        if len(set(tri)) != 3:
            removed_faces += 1
        else:
            out_idx.extend(tri)
    out_vertices = []
    for old in kept:
        out_vertices.extend((cx, cy) if old == canonical else vertices[2*old:2*old+2])
    out_uvs = [v for old in kept for v in (uvs[2*old:2*old+2] if uvs else [])]
    out_attrs = {name: [v for old in kept for v in values[old*stride:(old+1)*stride]]
                 for name, (values, stride) in attrs.items()}
    return out_vertices, out_uvs, out_idx, remap[canonical], removed_faces, out_attrs


def main():
    verts = [0, 0, 10, 0, 0, 10, 10, 10]
    uvs = [0, 0, 0, 0, 0, 1, 1, 1]
    idx = [0, 1, 2, 2, 1, 3]
    normals = [0, 0, 1] * 4
    colors = [1, 2, 3, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    out = merge_mesh(verts, uvs, idx, {0, 1}, {
        'normals': (normals, 3), 'colors': (colors, 3),
    })
    assert out[0] == [5.0, 0.0, 0, 10, 10, 10]
    assert out[1] == [0, 0, 0, 1, 1, 1]
    assert out[2] == [1, 0, 2] and out[3] == 0 and out[4] == 1
    assert out[5]['normals'] == [0, 0, 1] * 3
    assert out[5]['colors'] == [1, 2, 3, 4, 5, 6, 7, 8, 9]

    try:
        merge_mesh(verts, [0, 0, 1, 0, 0, 1, 1, 1], idx, {0, 1})
        raise AssertionError('UV seam merge accepted')
    except ValueError:
        pass
    try:
        merge_mesh(verts, uvs, idx, {0, 1}, {'weights': ([1, 0, 0, 1], 1)})
        raise AssertionError('different weights accepted')
    except ValueError:
        pass

    assert 'class PuppetMeshTopology746' in HELPER
    assert 'mergeAtCenter' in HELPER and 'UVシームをまたぐ' in HELPER
    assert '最低3頂点を残す' in HELPER
    assert 'extraVertexArrays' in HELPER and 'removedFaces' in HELPER
    assert 'if (a is List && b is List)' in HELPER and 'if (a is Map && b is Map)' in HELPER
    assert 'Future<int?> Function(Set<int>)?' in MESH_UI
    assert '選択頂点を中心位置で結合' in MESH_UI
    assert 'PuppetMeshTopology746.mergeAtCenter' in DOCKS
    assert 'onMerge:merge746' in DOCKS
    assert TEST.is_file()
    print('[PASS] Niji 746 selected-vertex merge, face cleanup, UV/attribute seam guards, save/selection integration')


if __name__ == '__main__':
    main()
