"""Independent reference for Foundation AudioDspFix33.MixSource415 (not Rust execution)."""
import math
H,S=480,240

def warp(n,a,b,m,preserve=True):
    src=[math.sin(math.tau*400*i/48000) for i in range(n)]
    def at(i): return src[i] if 0<=i<n else 0.
    def pos(i): return i*a/b if i<=b else a+(i-b)*(n-a)/(m-b)
    if not preserve:
        return [at(int(p))*(1-p%1)+at(int(p)+1)*(p%1) for p in map(pos,range(m))]
    tail=[0.]*H;out=[]
    for i in range(0,m,H):
        expected=pos(i);best=round(expected)
        if i:
            score=-math.inf
            for j in range(max(0,best-S),min(n-1,best+S)+1,4):
                aa=tail[::8];bb=[at(j+k) for k in range(0,H,8)]
                dot=sum(x*y for x,y in zip(aa,bb));a2=sum(x*x for x in aa);b2=sum(y*y for y in bb)
                q=dot/math.sqrt(max(1e-20,a2*b2))-.002*abs(j-expected)/S
                if q>score:score=q;best=j
        out.extend(tail[k]*(1-f)+at(best+k)*f for k in range(min(H,m-i)) for f in [1 if i==0 else k/H])
        tail=[at(best+H+k) for k in range(H)]
    return out

for n,a,b,m in [(24000,12000,6000,12000),(24000,12000,18000,36000),(24000,12000,24000,48000),(24000,12000,8000,24000)]:
    v=warp(n,a,b,m);assert len(v)==m and all(math.isfinite(x) for x in v)
    crosses=sum(v[i-1]<=0<v[i] for i in range(1001,m-2000));hz=crosses*48000/(m-3001)
    assert abs(hz-400)<30,hz
    print(f'WSOLA reference {n}->{m}, anchor {a}->{b}: {hz:.2f} Hz')
for n in [960,961,1000,4801,48000]:
    for a in [480,n//2,n-480]:
        z=n-a;lo_total=max(480,(a+1)//2)+max(480,(z+1)//2)
        for m in [lo_total,n,n*2]:
            low=max(480,(a+1)//2,m-2*z);high=min(2*a,m-max(480,(z+1)//2));assert low<=high
            for b in [low,high]:assert 480<=b<=2*a and a<=2*b and 480<=m-b<=2*z and z<=2*(m-b)
print('Anchor range reference: 45 configurations')
