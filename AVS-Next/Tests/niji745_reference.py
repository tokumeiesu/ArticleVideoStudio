#!/usr/bin/env python3
"""Source and reference checks for the shared GPU deformation stream and Niji mesh duplication."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STREAM = (ROOT / 'Core/avs_core/src/gpu_deform_stream745.rs').read_text()
SKIN = (ROOT / 'Core/avs_core/src/gpu_skin672.rs').read_text()
SKIN_WGSL = (ROOT / 'Core/avs_core/src/gpu_skin672.wgsl').read_text()
PUPPET = (ROOT / 'Core/avs_core/src/gpu_puppet653.rs').read_text()
PUPPET_WGSL = (ROOT / 'Core/avs_core/src/gpu_puppet653.wgsl').read_text()
POSE_STREAM = (ROOT / 'Core/avs_core/src/gpu_pose_stream716.rs').read_text()
LIB = (ROOT / 'Core/avs_core/src/lib.rs').read_text()
MESH = (ROOT / 'Flutter/lib/puppet_mesh610.dart').read_text()
DOCKS = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
HELPER = (ROOT / 'Flutter/lib/puppet_mesh_topology745.dart').read_text()
DART_TEST = ROOT / 'Flutter/test/mesh_topology745_test.dart'


def allocate(counts):
    cursor = 0
    out = []
    for count in counts:
        if count <= 0 or cursor + count > 2**32 - 1:
            raise ValueError('invalid range')
        out.append((cursor, count))
        cursor += count
    return out, cursor


def duplicate_mesh(vertices, uvs, indices, selected, offset=(12.0, -12.0)):
    count = len(vertices) // 2
    if len(vertices) < 6 or len(vertices) % 2 or (uvs and len(uvs) != len(vertices)):
        raise ValueError('bad mesh')
    if len(indices) % 3 or any(not isinstance(i, int) or i < 0 or i >= count for i in indices):
        raise ValueError('bad indices')
    if not selected or any(i < 0 or i >= count for i in selected):
        raise ValueError('bad selection')
    remap, out_vertices, out_uvs = {}, list(vertices), list(uvs)
    for old in sorted(selected):
        remap[old] = len(out_vertices) // 2
        out_vertices.extend((vertices[2*old] + offset[0], vertices[2*old+1] + offset[1]))
        if uvs:
            out_uvs.extend(uvs[2*old:2*old+2])
    out_indices = list(indices)
    faces = 0
    for i in range(0, len(indices), 3):
        tri = indices[i:i+3]
        if all(v in remap for v in tri):
            out_indices.extend(remap[v] for v in tri)
            faces += 1
    return out_vertices, out_uvs, out_indices, set(remap.values()), faces


def main():
    assert 'pub(crate) struct GpuDeformStream745' in STREAM
    assert 'pub(crate) fn reserve' in STREAM and 'pub(crate) fn begin_frame' in STREAM
    assert 'mod gpu_deform_stream745;' in LIB
    assert 'deform_stream745.begin_frame()' in PUPPET
    assert 'dispatch_gpu_into_buffer_at' in PUPPET
    assert 'range.base as f32' in PUPPET
    assert 'grid_v.y)+i' in PUPPET_WGSL
    assert 'dispatch_gpu_into_buffer_at' in SKIN
    assert 'output_base_points as f32' in SKIN
    assert 'output[u32(params.clip_x.z)+i]' in SKIN_WGSL
    assert 'deformation_stream_base_survives_uniform_packing' in POSE_STREAM

    ranges, total = allocate([4, 7, 1, 16])
    assert ranges == [(0, 4), (4, 7), (11, 1), (12, 16)] and total == 28
    try:
        allocate([2**32 - 1, 1])
        raise AssertionError('overflowing ranges accepted')
    except ValueError:
        pass
    try:
        allocate([0])
        raise AssertionError('empty range accepted')
    except ValueError:
        pass

    verts = [0, 0, 10, 0, 0, 10]
    uvs = [0, 0, 1, 0, 0, 1]
    indices = [0, 1, 2]
    v, uv, idx, selected, faces = duplicate_mesh(verts, uvs, indices, {0, 1, 2})
    assert v == [0, 0, 10, 0, 0, 10, 12, -12, 22, -12, 12, -2]
    assert uv == [0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]
    assert idx == [0, 1, 2, 3, 4, 5] and selected == {3, 4, 5} and faces == 1
    v, uv, idx, selected, faces = duplicate_mesh(verts, uvs, indices, {0, 2})
    assert len(v) == 10 and idx == [0, 1, 2] and selected == {3, 4} and faces == 0

    assert 'class PuppetMeshTopology745' in HELPER
    assert 'duplicatedFaces' in HELPER and 'selectedVertices' in HELPER
    assert '未対応の頂点属性' in HELPER and 'vendor extension' in HELPER
    assert 'extraVertexArrays' in HELPER and 'knownPerVertexKeys' in HELPER
    assert "param_name'] == 'deform'" in HELPER
    assert 'Future<Set<int>?> Function(Set<int>)?' in MESH and 'await widget.onDuplicate!' in MESH
    assert '選択頂点・接続面を複製' in MESH
    assert 'Future<Set<int>?> duplicate745' in DOCKS and 'PuppetMeshTopology745.duplicate' in DOCKS
    assert 'final committed=await save' in DOCKS
    assert DART_TEST.is_file()
    print('[PASS] Niji 745 shared GPU deformation ranges, no-readback output-base routing, and safe vertex/face duplication')


if __name__ == '__main__':
    main()
