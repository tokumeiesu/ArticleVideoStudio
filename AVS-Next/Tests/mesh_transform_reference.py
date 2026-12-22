"""Independent NumPy geometry checks; does not execute Rust or WGSL."""
import numpy as np
import math,struct
rng=np.random.default_rng(39)
def matrix(a,axis):
 c,s=np.cos(a),np.sin(a)
 return np.array(([[1,0,0],[0,c,-s],[0,s,c]],[[c,0,s],[0,1,0],[-s,0,c]],[[c,-s,0],[s,c,0],[0,0,1]])[axis])
def turn(p,a,axis):
 s,c=np.sin(np.float32(a)),np.cos(np.float32(a));x,y,z=p
 return np.array(((x,c*y-s*z,s*y+c*z),(c*x+s*z,y,-s*x+c*z),(c*x-s*y,s*x+c*y,z))[axis],dtype=np.float32)
def transform(p,a):
 for angle,axis in zip(a,(0,1,2,1,0)):p=turn(p,angle,axis)
 return p
max_pos=max_color=0.;count=0
for perspective in (False,True):
 for _ in range(1000):
  pts=rng.uniform(-4,4,(3,3));scale=rng.uniform(.25,1.5,3);angles=rng.uniform(-np.pi,np.pi,5)
  mat=np.eye(3)
  for a,i in zip(angles,(0,1,2,1,0)):mat=matrix(a,i)@mat
  transformed=(mat@(pts*scale).T).T
  n=np.cross(transformed[1]-transformed[0],transformed[2]-transformed[0]);n/=np.linalg.norm(n)
  p=pts.astype(np.float32);sc=scale.astype(np.float32);q=np.array([transform(x*sc,angles) for x in p]);nn=transform(np.cross((p[1]-p[0])*sc,(p[2]-p[0])*sc),angles);nn/=np.linalg.norm(nn)
  light=rng.normal(size=3);light/=np.linalg.norm(light);ambient=rng.random();rgb=rng.integers(0,256,3)
  intensity=ambient+(1-ambient)*np.clip(n@light,0,1);ii=np.float32(ambient)+(1-np.float32(ambient))*np.clip(nn@light.astype(np.float32),0,1)
  c=np.floor(rgb*intensity+.5);cc=np.floor(rgb*ii+.5);max_color=max(max_color,float(np.max(abs(c-cc))));assert np.max(abs(c-cc))<=1
  for a,b in zip(transformed,q):
   dep=1/(16-a[2]) if perspective else .5+a[2]/32;dd=np.float32(1)/(np.float32(16)-b[2]) if perspective else np.float32(.5)+b[2]/np.float32(32)
   factor=16*dep if perspective else 1;ff=np.float32(16)*dd if perspective else np.float32(1)
   xy=a[:2]*np.array([184/960,184/540])*factor;xy2=b[:2]*np.array([184/960,184/540],dtype=np.float32)*ff
   max_pos=max(max_pos,float(np.max(abs(xy-xy2))));assert np.max(abs(xy-xy2))<1e-5 and abs(dep-dd)<1e-6 and 0<dd<1
  count+=1
assert struct.calcsize('<24f')==96 and struct.calcsize('<37f')==148
assert 8192*148+96==1212512
print(f'[PASS] {count} independent transform/light/projection cases, max NDC error {max_pos:.3g}, max rounded RGB error {max_color:g}; layout 148/96 bytes; not shader execution')
