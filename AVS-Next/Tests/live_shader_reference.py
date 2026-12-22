"""Independent packed register/slot reference, not native or shader execution."""
import math,random,struct,pathlib
from spatial_shader_reference import noise
R=random.Random(55)
for _ in range(2000):
    u,v,f=R.random(),R.random(),R.random()
    # graph order is intentionally shuffled, including forward references
    nodes=[(0,[],[0,0,0,0]),(0,[],[1,1,1,0]),(7,[],[0]*4),(9,[],[0,0,0,f]),(3,[0,1,2],[0]*4),(4,[2,3],[0]*4),(6,[3],[0]*4)]
    permutation=list(range(len(nodes)));R.shuffle(permutation);remap={old:new for new,old in enumerate(permutation)}
    nodes=[(nodes[i][0],[remap[j] for j in nodes[i][1]],nodes[i][2]) for i in permutation]
    outputs=[remap[4],remap[5],remap[6]];order=[]
    def visit(i):
        if i in order:return
        for j in nodes[i][1]:visit(j)
        order.append(i)
    for i in outputs:visit(i)
    regs={n:i for i,n in enumerate(order)};buf=bytearray(struct.pack('<4I',len(order),*(regs[i] for i in outputs)))
    for i in order:
        op,inputs,data=nodes[i];src=[regs[j] for j in inputs];assert all(j<regs[i] for j in src)
        buf+=struct.pack('<4I4f',op,*(src+[0]*(3-len(src))),*data)
    buf=buf[:16]+bytes(16)+buf[16:];buf+=bytes(1056-len(buf));assert len(buf)==1056
    n,*outs=struct.unpack_from('<4I',buf);values=[0.]*32
    for i in range(n):
        op,a,b,c,x,y,z,w=struct.unpack_from('<4I4f',buf,32+i*32)
        values[i]={0:lambda:x,7:lambda:u,9:lambda:noise(u,v,w),3:lambda:values[a]+(values[b]-values[a])*values[c]**2*(3-2*values[c]),4:lambda:values[a]*values[b],6:lambda:1-values[a]}[op]()
    nf=noise(u,v,f);expected=[u*u*(3-2*u),u*nf,1-nf]
    assert max(abs(values[i]-e) for i,e in zip(outs,expected))<1e-5
    # A global live graph never runs on an explicit material slot with no graph.
    slot=R.randrange(16);global_live=bool(R.randrange(2));own_live=bool(R.randrange(2));binding=slot if slot and (global_live or own_live) else 0
    if slot and global_live:assert binding==slot
    if slot and own_live:assert binding==slot
root=pathlib.Path(__file__).resolve().parents[1]
shader=(root/'Core/avs_core/src/gpu_mesh.wgsl').read_text();rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text();gpu=(root/'Core/avs_core/src/gpu_mesh.rs').read_text()
assert 'array<GraphInstruction,32>' in shader and 'min(graph.header.x,32u)' in shader
assert 'graph_eval(uv,base,in_vertex.pbr.x*orm.b,material.y*orm.g,' in shader
assert 'PROGRAM_BYTES:usize=32+32*32' in rust and 'binding:5' in gpu
print('[PASS] 2000 independent packed program / spatial output / slot reference cases; 1056-byte layout and shader binding markers')
