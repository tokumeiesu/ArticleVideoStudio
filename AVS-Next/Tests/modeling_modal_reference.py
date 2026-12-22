"""Independent numeric reference for the ported orthographic projection and falloff.
Not a Dart or Flutter execution test."""
import math, random

def solve(axes, d):
    xx=sum(x*x for x,y in axes); xy=sum(x*y for x,y in axes); yy=sum(y*y for x,y in axes)
    det=xx*yy-xy*xy
    x=(yy*d[0]-xy*d[1])/det; y=(xx*d[1]-xy*d[0])/det
    return [a*x+b*y for a,b in axes]

def weight(distance,radius,kind):
    t=max(0,min(1,1-distance/radius))
    return (t*t*(3-2*t),t,t*t)[kind]

if __name__=='__main__':
    r=random.Random(184)
    for _ in range(5000):
        a,b=r.uniform(-math.pi,math.pi),r.uniform(-math.pi,math.pi)
        scale=[r.uniform(.25,1.5) for _ in range(3)]
        # first two screen rows of orthographic rotation, with nonuniform local scale
        axes=[(math.cos(a)*scale[0],-math.sin(b)*math.sin(a)*scale[0]),(0,-math.cos(b)*scale[1]),(math.sin(a)*scale[2],math.sin(b)*math.cos(a)*scale[2])]
        d=[r.uniform(-100,100),r.uniform(-100,100)]
        w=solve(axes,d)
        assert all(abs(sum(w[i]*axes[i][j] for i in range(3))-d[j])<1e-8 for j in range(2))
        radius=r.uniform(.05,100)
        for kind in range(3):
            assert weight(0,radius,kind)==1 and weight(radius,radius,kind)==0
            d1,d2=sorted([r.uniform(0,2*radius),r.uniform(0,2*radius)])
            assert 0<=weight(d2,radius,kind)<=weight(d1,radius,kind)<=1
    assert weight(2,4,0)==.5 and weight(2,4,1)==.5 and weight(2,4,2)==.25
    print('[PASS] 5000 independent view-plane and proportional-falloff cases (not Dart execution)')
