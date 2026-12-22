"""Independent orthographic projection, edge snap and local point references. No Flutter execution."""
import random,math
R=random.Random(87)
def mix(a,b,t):return tuple(x*(1-t)+y*t for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return a[0]*b[1]-a[1]*b[0]
def close(a,b):return math.dist(a,b)<1e-9
for case in range(500):
 a,b,c=(0.,0.,0.),(1.,0.,0.),(0.,1.,0.)
 yaw,pitch=R.uniform(-1.,1.),R.uniform(-1.,1.);sx,sy,sz=[R.uniform(.5,2) for _ in range(3)];zoom=R.uniform(20,300);pan=(R.uniform(-300,300),R.uniform(-300,300))
 def transform(p):
  x,y,z=p[0]*sx,p[1]*sy,p[2]*sz
  x,z=x*math.cos(yaw)+z*math.sin(yaw),-x*math.sin(yaw)+z*math.cos(yaw)
  return x,y*math.cos(pitch)-z*math.sin(pitch),y*math.sin(pitch)+z*math.cos(pitch)
 def project(p):
  x,y,z=transform(p);return pan[0]+x*zoom,pan[1]-y*zoom
 pa,pb,pc=map(project,(a,b,c));t=R.uniform(.01,.99);d=sub(pb,pa);q=project(mix(a,b,t));l=math.hypot(*d);shift=R.uniform(-10,10);tap=(q[0]-d[1]/l*shift,q[1]+d[0]/l*shift)
 recovered=dot(sub(tap,pa),d)/dot(d,d);assert abs(recovered-t)<1e-12
 assert close(mix(pa,pb,recovered),q) and close(mix(a,b,recovered),mix(b,a,1-recovered))
 # compare screen-area barycentrics with independently solved 2x2 system
 u,v=R.random(),R.random();u,v=u/(1+u+v),v/(1+u+v) # interior regardless
 p=(u,v,0.);q=project(p);det=cross(sub(pb,pa),sub(pc,pa));w=(cross(sub(pb,q),sub(pc,q))/det,cross(sub(pc,q),sub(pa,q))/det,cross(sub(pa,q),sub(pb,q))/det)
 x,y=sub(q,pa);(ax,ay),(bx,by)=sub(pb,pa),sub(pc,pa);sol=((x*by-y*bx)/det,(ax*y-ay*x)/det,0.)
 assert close(sol,p) and close((w[1],w[2],0.),p) and abs(sum(w)-1)<1e-10
 # Two camera-space triangles with the same screen projection but distinct depths.
 ca,cb,cc=map(transform,(a,b,c));depth=sum(wi*vi[2] for wi,vi in zip(w,(ca,cb,cc)))
 # Independent ray-plane intersection in camera coordinates.
 ab,ac=sub(cb,ca),sub(cc,ca);normal=(ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0])
 cx,cy=(q[0]-pan[0])/zoom,-(q[1]-pan[1])/zoom
 ray_z=(dot(normal,ca)-normal[0]*cx-normal[1]*cy)/normal[2]
 assert abs(depth-ray_z)<1e-10
 offset=R.uniform(.01,3);front=tuple((vi[0],vi[1],vi[2]+offset) for vi in (ca,cb,cc));front_z=sum(wi*vi[2] for wi,vi in zip(w,front))
 assert abs(front_z-depth-offset)<1e-10 and front_z>depth+1e-6
 # At the exact boundary crossing the same depth rule rejects the rear edge.
 edge_z=mix(ca,cb,t)[2];assert abs(mix(front[0],front[1],t)[2]-edge_z-offset)<1e-10
print('[PASS] 500 projected edges and interior points: canonical fractions, local barycentrics, depth ordering')
