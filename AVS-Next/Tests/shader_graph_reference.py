"""Independent Python reference for constant node math, order and metadata limits.
Does not run Dart, Rust or GPU code; compiler/runtime tests are separate.
"""
import json, random, math
from pathlib import Path
KINDS={'rgb':(True,()),'value':(False,()),'mix_rgb':(True,(True,True,False)), 'color_ramp':(True,(True,True,False)), 'multiply':(False,(False,False)), 'add':(False,(False,False)), 'invert':(False,(False,))}

def node(kind, inputs=(), rgb=(255,255,255), value=.5):
    return dict(kind=kind, rgb=list(rgb), value=value, inputs=list(inputs), x=30, y=40)

def evaluate(graph):
    assert set(graph)=={'version','nodes','outputs'} and graph['version']==1
    nodes=graph['nodes'];out=graph['outputs'];assert 1<=len(nodes)<=32 and len(out)==5
    for n in nodes:
        assert set(n)=={'kind','rgb','value','inputs','x','y'} and n['kind'] in KINDS
        assert len(n['rgb'])==3 and all(type(c) is int and 0<=c<=255 for c in n['rgb'])
        assert 0<=n['value']<=1 and 0<=n['x']<=1000 and 0<=n['y']<=800
        assert len(n['inputs'])==len(KINDS[n['kind']][1])
    values={}; visiting=set()
    def resolve(i,color):
        assert type(i) is int and 0<=i<len(nodes) and KINDS[nodes[i]['kind']][0]==color and i not in visiting
        if i in values:return values[i]
        visiting.add(i);n=nodes[i];k=n['kind'];args=[resolve(j,c) for j,c in zip(n['inputs'],KINDS[k][1])]
        if k=='rgb':v=tuple(c/255/12.92 if c/255<=.04045 else ((c/255+.055)/1.055)**2.4 for c in n['rgb'])
        elif k=='value':v=n['value']
        elif k=='multiply':v=args[0]*args[1]
        elif k=='add':v=min(1,args[0]+args[1])
        elif k=='invert':v=1-args[0]
        else:
            t=args[2];t=t*t*(3-2*t) if k=='color_ramp' else t
            v=tuple(a+(b-a)*t for a,b in zip(args[0],args[1]))
        visiting.remove(i);values[i]=v;return v
    for i,n in enumerate(nodes):resolve(i,KINDS[n['kind']][0])
    return [resolve(i,c) for i,c in zip(out,[True,False,False,False,False])]

rng=random.Random(52)
for _ in range(2000):
    a,b,c=[rng.random() for i in range(3)]
    g={'version':1,'nodes':[node('mix_rgb',(2,1,3)),node('rgb',rgb=(255,255,255)),node('rgb',rgb=(0,0,0)),node('value',value=a),node('value',value=b),node('value',value=c),node('multiply',(3,4)),node('add',(4,5)),node('invert',(5,)),node('color_ramp',(2,1,3))], 'outputs':[0,6,7,8,3]}
    color,metal,rough,emission,opacity=evaluate(json.loads(json.dumps(g)))
    assert all(abs(x-a)<1e-12 for x in color) and abs(metal-a*b)<1e-12 and rough==min(1,b+c) and emission==1-c and opacity==a
    g['outputs'][0]=9;assert all(abs(x-a*a*(3-2*a))<1e-12 for x in evaluate(g)[0])
    # A non-topological ordering above is deliberate. A cycle in an unused node must also fail.
    g['nodes'][6]['inputs'][0]=6
    try:evaluate(g)
    except AssertionError:pass
    else:raise AssertionError('cycle accepted')
print('[PASS] 2000 independent constant graph math/forward-link/roundtrip cases; 2000 cycle rejections')

def reject(g):
    try:evaluate(g)
    except (AssertionError,KeyError,TypeError):return
    raise AssertionError('invalid graph accepted')
g={'version':1,'nodes':[node('rgb'),node('value')],'outputs':[0,1,1,1,1]}
for out in [[1,1,1,1,1],[0,-1,1,1,1],[0,99,1,1,1],[0,1]]:reject({**g,'outputs':out})
reject({**g,'nodes':g['nodes']+[node('invert',(-1,))]})
reject({**g,'nodes':g['nodes']+[node('invert',(0,))]})
reject({**g,'nodes':[node('rgb')]*33})
reject({**g,'nodes':[dict(g['nodes'][0],x=1001),g['nodes'][1]]})
print('[PASS] 8 independent type, missing link, bounds and layout rejection cases')
# Link checks are source assertions, not execution.
root=Path(__file__).resolve().parents[1]
dart=(root/'Flutter/lib/mesh_shader_graph.dart').read_text();rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text()
assert all(k in dart for k in KINDS) and 'self.outputs.iter().zip([true,false,false,false,false,false])' in rust
