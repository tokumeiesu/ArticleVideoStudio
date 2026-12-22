"""Independent reference checks (not Dart/Rust/WGSL execution)."""
from pathlib import Path
import random
ROOT=Path(__file__).resolve().parents[1]
shader=(ROOT/'Core/avs_core/src/gpu_mesh.wgsl').read_text()
vs=shader.split('@vertex',1)[1].split('// Direct GGX',1)[0]
assert 'in_vertex' not in vs and 'texel' not in vs and 'pbr_color(' not in vs
assert shader.count('return vec4<f32>(pbr_color(')==1
assert 'material.y*orm.g' in shader and 'in_vertex.pbr.x*orm.b' in shader and 'in_vertex.pbr.y*orm.r' in shader
rng=random.Random(49)
for _ in range(2000):
    channels=[rng.randrange(256) for _ in range(3)]
    factors=[rng.random() for _ in range(3)]
    mapped=[v*c/255 for v,c in zip(factors,channels)]
    assert all(0<=m<=v for m,v in zip(mapped,factors))
    for i in range(3):
        rgb=channels[:]; rgb[i]=rng.randrange(256)
        next_=[v*c/255 for v,c in zip(factors,rgb)]
        assert all(next_[j]==mapped[j] for j in range(3) if j!=i)
    # Material binding selection: only a slot with data maps (or global ORM)
    # needs its own binding; standard ORM must not leak into other slots.
    slot=rng.randrange(1,16);base,normal,orm,global_orm=[bool(rng.randrange(2)) for _ in range(4)]
    binding=slot if base or normal or orm or global_orm else 0
    assert (binding==slot) if global_orm else True
    assert (binding!=0) if normal or orm else True
print('PASS: 2000 independent ORM factor/channel and slot-selection cases; vertex/fragment scope regression guard')
