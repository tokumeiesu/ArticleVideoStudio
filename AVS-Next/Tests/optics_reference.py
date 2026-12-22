"""Independent optical math / ordering checks; not native shader execution."""
import random,math,struct
r=random.Random(51)
def over(a,b):
    alpha=a[3]+b[3]*(1-a[3])
    return tuple((a[i]*a[3]+b[i]*b[3]*(1-a[3]))/alpha if alpha else 0 for i in range(3))+(alpha,)
for _ in range(2000):
    a=tuple(r.random() for _ in range(4));b=tuple(r.random() for _ in range(4));q=over(a,b)
    assert all(0<=v<=1.00000001 for v in q)
    assert all(abs(q[i]*q[3]-(a[i]*a[3]+b[i]*b[3]*(1-a[3])))<1e-12 for i in range(3))
    ior=r.uniform(1,2.5);angle=r.uniform(0,math.pi/2);eta=1/ior
    k=1-eta*eta*math.sin(angle)**2
    assert k>=0
    assert abs((eta*math.sin(angle))**2+k-1)<1e-12
    f0=((ior-1)/(ior+1))**2;assert 0<=f0<=9/49+1e-12
    data=struct.pack('<37f',*([0.]*34+[a[3],ior,b[3]]));assert len(data)==148
    assert all(abs(x-y)<1e-6 for x,y in zip(struct.unpack_from('<3f',data,136),(a[3],ior,b[3])))
assert over((1,0,0,.5),(0,0,0,0))==(1,0,0,.5)
q=over((0,0,1,.5),(1,0,0,.5));assert q==(1/3,0,2/3,.75)
assert 1-1.5**2*math.sin(math.pi/3)**2<0 # total internal reflection
print('[PASS] 2000 independent straight/premultiplied alpha, IOR/Snell and 148-byte layout cases; total internal reflection check')
