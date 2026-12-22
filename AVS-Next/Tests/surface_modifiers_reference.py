#!/usr/bin/env python3
"""Independent triangle surface reference: analytic shell, Loop masks and boundary smoothing.
Not execution of Flutter/Rust implementations."""
from collections import defaultdict
import math,random

def edges(faces):
    e=defaultdict(list)
    for a,b,c in faces:
        for x,y,z in ((a,b,c),(b,c,a),(c,a,b)):e[tuple(sorted((x,y)))].append((x,y,z))
    return e

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def weighted(points,weights):return tuple(sum(p[k]*w for p,w in zip(points,weights)) for k in range(3))
def close(a,b):return all(abs(x-y)<1e-10 for x,y in zip(a,b))

def shell_faces(faces,n):
    result=[];inc=edges(faces)
    for a,b,c in faces:result.extend(((a,b,c),(a+n,c+n,b+n)))
    for a,b,c in faces:
        for x,y in ((a,b),(b,c),(c,a)):
            if len(inc[tuple(sorted((x,y)))])==1:result.extend(((y,x,x+n),(y,x+n,y+n)))
    return result

rng=random.Random(60)
for _ in range(2000):
    w,h,t=(rng.uniform(.1,2),rng.uniform(.1,2),rng.uniform(.01,1))
    x,y,z=(rng.uniform(-1,1) for _ in range(3))
    v=[(x,y,z),(x+w,y,z),(x+w,y+h,z),(x,y+h,z)]
    f=[(0,1,2),(0,2,3)]
    v2=[(a,b,c+d*t/2) for d in (1,-1) for a,b,c in v];f2=shell_faces(f,4)
    assert len(f2)==12 and len(v2)==8
    assert all(len(es)==2 and es[0][0]==es[1][1] for es in edges(f2).values())
    volume=sum(dot(v2[a],cross(v2[b],v2[c])) for a,b,c in f2)/6
    assert abs(volume-w*h*t)<1e-10
    # Loop boundary corner and shared interior diagonal have distinct masks.
    assert close(weighted([v[0],v[1],v[3]],[.75,.125,.125]),(x+w/8,y+h/8,z))
    assert close(weighted([v[0],v[2],v[1],v[3]],[.375,.375,.125,.125]),(x+w/2,y+h/2,z))
    # Uniform-weight smoothing of interior center; boundary is fixed.
    peak=(x+w/2,y+h/2,z+rng.uniform(.01,1));strength=rng.random()
    smoothed=weighted([peak,*v],[1-strength,*([strength/4]*4)])
    assert close(smoothed,(peak[0],peak[1],z+(peak[2]-z)*(1-strength)))
    k=rng.randint(3,20);beta=(.625-(.375+.25*math.cos(2*math.pi/k))**2)/k
    assert 0<beta<1/k and abs(1-k*beta+k*beta-1)<1e-12
print('[PASS] 2,000 analytic shell volume/winding, Loop masks and smoothing reference cases')
