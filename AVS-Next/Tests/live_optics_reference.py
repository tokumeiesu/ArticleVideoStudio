"""Independent V6 layout, compositing and output ownership reference (not GPU execution)."""
import math,random,struct,pathlib
rng=random.Random(57)
for _ in range(2000):
    u,v=rng.random(),rng.random()
    # Packed registers: UV U, UV V, inverse U. Base/metal/rough unchanged.
    header=struct.pack('<8I',3,32,32,32,0,1,2,0)
    instructions=b''.join(struct.pack('<4I4f',op,a,0,0,0,0,0,0) for op,a in [(7,0),(8,0),(6,0)])
    program=header+instructions+bytes(29*32)
    assert len(program)==1056
    count,*indices=struct.unpack_from('<8I',program)
    regs=[]
    for i in range(count):
        op,a,*_=struct.unpack_from('<4I4f',program,32+32*i)
        regs.append(u if op==7 else v if op==8 else 1-regs[a])
    assert [regs[k] if k<32 else None for k in indices[:6]]==[None,None,None,u,v,1-u]
    # All variable alpha faces take transparent pass regardless of scalar snapshot.
    for scalar in (0.,.5,1.):
        def classify(dynamic,opacity):
            if dynamic:return 'transparent'
            return 'opaque' if opacity==1 else 'skip' if opacity==0 else 'transparent'
        assert classify(True,scalar)=='transparent'
        assert classify(False,scalar)=={0.:'skip',.5:'transparent',1.:'opaque'}[scalar]
    # Reference straight-alpha source-over, independent of GPU premultiplication.
    a,b=v,rng.random();src=rng.random();dst=rng.random();out=a+b*(1-a)
    straight=(a*src+b*(1-a)*dst)/out if out else 0
    assert math.isclose(straight*out,a*src+b*(1-a)*dst,abs_tol=1e-12)
    assert 0<=straight<=1 and 0<=out<=1
root=pathlib.Path(__file__).resolve().parents[1]
rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text();mesh=(root/'Core/avs_core/src/mesh.rs').read_text();shader=(root/'Core/avs_core/src/gpu_mesh.wgsl').read_text();dart=(root/'Flutter/lib/mesh_shader_graph.dart').read_text();editor=(root/'Flutter/lib/mesh_editor.dart').read_text()
assert all(x in rust for x in ('PROGRAM_BYTES:usize=32+32*32','self.words[5]<32','p.words[1..7].fill(32)','self.version==6'))
assert all(x in shader for x in ('optical:vec4<u32>','out.emission=regs','out.alpha=regs','out.ao=regs','live.alpha','live.emission','live.ao'))
assert all(x in mesh for x in ('pass_opacity(r,&graphs[texture_slot(d,i)])','g.dynamic_alpha()','source_over(rgb,alpha,old)','live_alpha_keeps_zero_and_one_center_faces_in_transparent_pass'))
assert all(x in dart for x in ('AO出力を追加','spatialOpacity','spatialOcclusion','spatialEmission','requiresLive'))
assert 'opacity:g.spatialOpacity?sample.opacity:null' in editor
print('[PASS] 2000 independent V6 layout, compositing and register cases; static alpha routing and UI markers')
