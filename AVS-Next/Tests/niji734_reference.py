#!/usr/bin/env python3
"""DepthBone GPU resource reuse and Niji multi-node transform contract."""
from pathlib import Path
import math
import random

ROOT = Path(__file__).resolve().parents[1]


def capacity(current, required, limit):
    if required <= 0:
        raise ValueError('zero buffer')
    rounded = max(4, 1 << (required - 1).bit_length())
    result = max(current, rounded)
    if result > limit:
        raise ValueError('limit')
    return result


def batch_transform(nodes, indices, translation_x=None, translation_y=None, rotation=None, scale_x=None, scale_y=None, reset=False):
    if not indices or any(i < 0 or i >= len(nodes) for i in indices):
        raise ValueError('selection')
    for value, bound, allow_zero in ((translation_x, 1e9, True), (translation_y, 1e9, True), (scale_x, 1e6, False), (scale_y, 1e6, False)):
        if value is not None and (not math.isfinite(value) or abs(value) > bound or (not allow_zero and abs(value) < 1e-6)):
            raise ValueError('scalar')
    if rotation is not None and (not math.isfinite(rotation) or abs(rotation) > 1e6):
        raise ValueError('rotation')
    if any(nodes[i].get('lockToRoot') or nodes[i].get('pinToMesh') for i in indices) and (reset or translation_x is not None or translation_y is not None or rotation is not None or scale_x is not None or scale_y is not None):
        raise ValueError('locked')
    out = [dict(node, transform=dict(node.get('transform', {}))) for node in nodes]
    for i in indices:
        tr = out[i]['transform']
        if reset:
            tr.update(trans=[0., 0., 0.], rot=[0., 0., 0.], scale=[1., 1.])
            continue
        if translation_x is not None or translation_y is not None:
            old = list(tr.get('trans', [0., 0., 0.])); old += [0.] * (3-len(old))
            if translation_x is not None: old[0] = translation_x
            if translation_y is not None: old[1] = translation_y
            tr['trans'] = old
        if rotation is not None:
            old = list(tr.get('rot', [0., 0., 0.])); old += [0.] * (3-len(old)); old[2] = rotation; tr['rot'] = old
        if scale_x is not None or scale_y is not None:
            old = list(tr.get('scale', [1., 1.])); old += [1.] * (2-len(old))
            if scale_x is not None: old[0] = scale_x
            if scale_y is not None: old[1] = scale_y
            tr['scale'] = old
    return out


def rebase_selection(previous, current, selected, range_base, anchor, primary, same_model=True):
    if not same_model or previous[primary]['uuid'] != current[primary]['uuid']:
        return {primary}, {primary}, primary
    by_uuid = {}
    for index, node in enumerate(current):
        key = node.get('uuid')
        if key in by_uuid:
            return {primary}, {primary}, primary
        by_uuid[key] = index
    old_ids = [previous[i].get('uuid') for i in selected]
    base_ids = [previous[i].get('uuid') for i in range_base]
    anchor_id = previous[anchor].get('uuid')
    if any(key not in by_uuid for key in old_ids + base_ids + [anchor_id]):
        return {primary}, {primary}, primary
    return {by_uuid[key] for key in old_ids}, {by_uuid[key] for key in base_ids}, by_uuid[anchor_id]


def main():
    # Capacity planner is monotonic, power-of-two rounded and bounded.
    rng = random.Random(734)
    for _ in range(5000):
        current = 0 if rng.randrange(2) else 1 << rng.randrange(2, 17)
        required = rng.randrange(1, 1 << 17)
        result = capacity(current, required, 1 << 18)
        assert result >= max(current, required) and result & (result - 1) == 0
        assert capacity(result, max(1, required // 2), 1 << 18) == result
    try:
        capacity(0, 1 << 19, 1 << 18)
    except ValueError:
        pass
    else:
        raise AssertionError('oversize buffer admitted')

    # Absolute multi-edit preserves per-node Z channels and opaque transform data.
    for _ in range(1500):
        nodes = []
        for i in range(6):
            nodes.append({'uuid': i + 1, 'transform': {
                'trans': [rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)],
                'rot': [rng.random(), rng.random(), rng.random()],
                'scale': [rng.uniform(.2, 3), rng.uniform(.2, 3)],
                'vendorPivot': [rng.random(), rng.random()],
            }})
        before = [dict(n, transform=dict(n['transform'])) for n in nodes]
        tx, ty, rz, sx, sy = (rng.uniform(-20, 20), rng.uniform(-20, 20), rng.uniform(-3, 3), rng.uniform(.1, 4), rng.uniform(.1, 4))
        out = batch_transform(nodes, {1, 3, 5}, tx, ty, rz, sx, sy)
        for i in (1, 3, 5):
            assert out[i]['transform']['trans'] == [tx, ty, before[i]['transform']['trans'][2]]
            assert out[i]['transform']['rot'] == [*before[i]['transform']['rot'][:2], rz]
            assert out[i]['transform']['scale'] == [sx, sy]
            assert out[i]['transform']['vendorPivot'] == before[i]['transform']['vendorPivot']
        for i in (0, 2, 4):
            assert out[i] == before[i]
        assert nodes == before
        only_x = batch_transform(nodes, {1, 3}, translation_x=12.0, scale_x=1.5)
        assert only_x[1]['transform']['trans'][1:] == before[1]['transform']['trans'][1:]
        assert only_x[3]['transform']['trans'][1:] == before[3]['transform']['trans'][1:]
        assert only_x[1]['transform']['scale'][1] == before[1]['transform']['scale'][1]
        assert only_x[3]['transform']['scale'][1] == before[3]['transform']['scale'][1]

    # Stable UUID rebasing preserves multi-selection through property-save document copies.
    for _ in range(1000):
        ids = rng.sample(range(1, 1000000), 12)
        previous = [{'uuid': value, 'opacity': 1.0} for value in ids]
        current = [{'uuid': value, 'opacity': rng.random()} for value in ids]
        selected = set(rng.sample(range(12), rng.randrange(1, 7)))
        primary = rng.choice(tuple(selected)); anchor = rng.randrange(12); baseline = set(rng.sample(range(12), rng.randrange(1, 7)))
        got, got_base, got_anchor = rebase_selection(previous, current, selected, baseline, anchor, primary)
        assert got == selected and got_base == baseline and got_anchor == anchor
        reset, reset_base, reset_anchor = rebase_selection(previous, current, selected, baseline, anchor, primary, same_model=False)
        assert reset == {primary} and reset_base == {primary} and reset_anchor == primary
        missing = current[:-1]
        if primary != 11 and (11 in selected or 11 in baseline or anchor == 11):
            got, got_base, got_anchor = rebase_selection(previous, missing, selected, baseline, anchor, primary)
            assert got == {primary} and got_base == {primary} and got_anchor == primary

    gpu = (ROOT / 'Core/avs_core/src/gpu_skin672.rs').read_text()
    renderer = (ROOT / 'Core/avs_core/src/gpu.rs').read_text()
    batch = (ROOT / 'Flutter/lib/puppet_node_selection732.dart').read_text()
    docks = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
    selection = (ROOT / 'Flutter/lib/puppet_node_selection732.dart').read_text()
    assert 'pub(crate) struct DepthSkinner672' in gpu
    assert 'pipeline:wgpu::ComputePipeline' in gpu and 'ReusableBuffer672' in gpu
    assert 'create_compute_pipeline' in gpu.split('pub(crate) fn dispatch', 1)[0]
    assert 'queue.write_buffer(self.points.get()' in gpu and 'queue.write_buffer(self.sources.get()' in gpu
    assert 'pub(crate) fn dispatch(&mut self' in gpu and 'self.readback.get().unmap()' in gpu
    assert 'depth_skinner672:Option<crate::gpu_skin672::DepthSkinner672>' in renderer
    assert 'get_or_insert_with(||crate::gpu_skin672::DepthSkinner672::new(device))' in renderer
    for token in ('translationX', 'translationY', 'rotationZ', 'scaleX', 'scaleY', 'resetTransform', 'lockToRoot', 'pinToMesh'):
        assert token in batch
    assert 'identity:model[\'id\']' in docks and 'byUuid' in selection and '_identity == identity' in selection
    for token in ('移動 X', '移動 Y', '回転 Z (°)', 'スケール X', 'スケール Y', '変形をリセット'):
        assert token in docks
    assert (ROOT / 'Flutter/test/niji732_test.dart').is_file()
    print('[PASS] DepthBone GPU pipeline and bounded reusable-buffer source contract')
    print('[PASS] 5,000 capacity cases, 1,500 multi-node transforms and 1,000 UUID selection rebases')


if __name__ == '__main__':
    main()
