"""Independent non-destructive selector/weighted-volume reference (not Rust/Dart execution)."""
import math, random, copy
r=random.Random(73)
def select(normals, marks, mode):
    return {edge:(marks.get(edge,0) if mode==2 else 1.) for edge,(a,b) in normals.items()
            if (marks.get(edge,0)>0 if mode==2 else sum(x*y for x,y in zip(a,b)) < (math.cos(math.pi/6) if mode==1 else 1.)-1e-8)}
for _ in range(500):
    angles=[r.uniform(.1,180) for _ in range(8)]
    normals={i:((1.,0.,0.),(math.cos(math.radians(a)),math.sin(math.radians(a)),0.)) for i,a in enumerate(angles)}
    weights={i:r.choice([0.,.25,.5,1.]) for i in range(8)}
    saved=copy.deepcopy((normals,weights))
    for mode in range(3):
        got=select(normals,weights,mode)
        expect={i for i,a in enumerate(angles) if (weights[i]>0 if mode==2 else a>(30 if mode==1 else 0))}
        assert set(got)==expect
        if mode==2: assert all(v==weights[k] for k,v in got.items())
    assert (normals,weights)==saved
assert not select({0:((1.,0.,0.),(1.,0.,0.))},{},0)
assert not select({0:((1.,0.,0.),(0.,1.,0.))},{},2)
for _ in range(500):
    x,y,z=[r.uniform(.7,1.8) for _ in range(3)]
    width=r.uniform(.1,.4); weight=r.uniform(.2,1.); depth=width*weight
    leg=math.sqrt(2)*depth
    assert leg<2*min(x,y)
    a,b,c=(x,y-leg),(x-leg,y),(x,y)
    area=abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))/2
    volume=8*x*y*z-2*z*area
    assert math.isclose(volume,8*x*y*z-2*z*depth**2,rel_tol=1e-12)
    assert math.isclose((a[0]+a[1])/math.sqrt(2),(x+y)/math.sqrt(2)-depth,abs_tol=1e-12)
    assert 0<volume<8*x*y*z
print('[PASS] 500 selector/immutability and 500 weighted analytic edge-chamfer volume cases (independent reference)')
