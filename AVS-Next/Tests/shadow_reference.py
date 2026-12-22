"""Independent shadow map projection and PCF verification against analytic ray-plane intersection.
No Rust, WGSL or Dart execution is implied.
"""
import math, random
import numpy as np
rng=random.Random(90)
N=512
E=12
count=0
for k in range(300):
    l=np.array([rng.uniform(-1,1) for _ in range(3)]);l/=np.linalg.norm(l)
    up=np.array([1.,0,0]) if abs(l[1])>.99 else np.array([0.,1,0])
    x=np.cross(up,l);x/=np.linalg.norm(x);y=np.cross(l,x);basis=np.array([x,y,l])
    assert np.allclose(basis@basis.T,np.eye(3)) and np.linalg.det(basis)>0
    # Oblique planar square, constructed in the light basis, with analytic depth at each sample.
    cx,cy=[rng.uniform(-2,2) for _ in range(2)];half=rng.uniform(.5,1.5);z=rng.uniform(.5,2);sx,sy=[rng.uniform(-.25,.25) for _ in range(2)]
    local=np.array([[cx+dx,cy+dy,z+sx*dx+sy*dy] for dx,dy in [(-half,-half),(half,-half),(half,half),(-half,half)]])
    world=local@basis; q=world@basis.T
    proj=np.column_stack(((.5+q[:,0]/24)*N,(.5-q[:,1]/24)*N,q[:,2]))
    # 3x3 samples at arbitrary receiver; compute triangle depth with barycentric solve.
    for dx,dy in [(0,0),(half,0),(half+.4,0)]:
        recv=np.array([cx+dx,cy+dy,z-.6]);p=recv@basis;assert np.allclose(p@basis.T,recv)
        ix,iy=np.floor([(.5+recv[0]/24)*N,(.5-recv[1]/24)*N]).astype(int)
        actual=expected=0
        for j in range(-1,2):
            for i in range(-1,2):
                uv=np.array([ix+i+.5,iy+j+.5]);lightxy=np.array([(uv[0]/N-.5)*24,(.5-uv[1]/N)*24]);
                if max(abs(lightxy[0]-cx),abs(lightxy[1]-cy))<=half and z+sx*(lightxy[0]-cx)+sy*(lightxy[1]-cy)>recv[2]+.08:expected+=1
                depth=-math.inf
                for tri in [[0,1,2],[0,2,3]]:
                    a,b,c=proj[tri];w=np.linalg.solve(np.column_stack((b[:2]-a[:2],c[:2]-a[:2])),uv-a[:2]);u=1-w.sum()
                    if min(u,*w)>=-1e-9:depth=max(depth,u*a[2]+w[0]*b[2]+w[1]*c[2])
                actual+=depth>recv[2]+.08
        assert actual==expected
        for strength in [0,.25,1]:
            visibility=1-strength*actual/9;assert 0<=visibility<=1
            # Ambient, direct, emission are independent; only direct attenuated.
            assert math.isclose(.25+.1+.5*visibility,.85-.5*strength*expected/9)
        count+=1
    # Verify the reciprocal-depth reconstruction used for perspective interpolation.
    v=world[:3];w=np.array([.2,.3,.5]);inv=1/(16-v[:,2]);weights=w*inv;weights/=weights.sum();p=weights@v
    screen=w@(v[:,:2]*(16*inv[:,None]));zz=w@inv
    assert np.allclose(p[:2],screen/(16*zz)) and abs(p[2]-(16-1/zz))<1e-12
print(f'[PASS] 300 directional bases, {count} PCF queries, 8100 sample comparisons, 300 perspective reconstructions')
