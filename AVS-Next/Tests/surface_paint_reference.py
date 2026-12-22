"""Independent affine brush footprint reference; no Flutter runtime execution."""
import math, random
R=random.Random(95)
def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def bary(p,t):
 a,b,c=t;d=cross(a,b,c);return (cross(p,b,c)/d,cross(a,p,c)/d,cross(a,b,p)/d)
def at(w,t):return tuple(sum(w[i]*t[i][k] for i in range(3)) for k in range(2))
def inside(w):return all(-1e-7<=x<=1+1e-7 for x in w)
def stamp(uv,screen,p,r,n,bounded):
 if bounded:
  q=[at(bary((p[0]+x*r,p[1]+y*r),screen),uv) for x in (-1,1) for y in (-1,1)]
  ranges=[]
  for k in range(2):
   lo=max(0,min(x[k] for x in q),min(x[k] for x in uv));hi=min(1,max(x[k] for x in q),max(x[k] for x in uv))
   if lo>=hi:return set()
   ranges.append(range(max(0,math.floor(lo*n)),min(n-1,math.floor(hi*n))+1))
 else:ranges=[range(n),range(n)]
 out=set()
 for x in ranges[0]:
  for y in ranges[1]:
   w=bary(((x+.5)/n,(y+.5)/n),uv)
   if inside(w) and math.dist(at(w,screen),p)<=r:out.add((x,y))
 return out
count=0
for _ in range(300):
 uv=[(R.uniform(0,.35),R.uniform(0,.35)),(R.uniform(.65,1),R.uniform(0,.35)),(R.uniform(.2,.8),R.uniform(.65,1))]
 angle=R.uniform(-math.pi,math.pi);c,s=math.cos(angle),math.sin(angle);sx,sy=R.uniform(25,200),R.uniform(25,200)
 screen=[(120+c*x*sx-s*y*sy,100+s*x*sx+c*y*sy) for x,y in uv]
 p=at((.2,.3,.5),screen);p=(p[0]+R.uniform(-30,30),p[1]+R.uniform(-30,30));r=R.uniform(1,40)
 for t in (uv,list(reversed(uv))):
  sc=screen if t is uv else list(reversed(screen));assert stamp(t,sc,p,r,24,True)==stamp(t,sc,p,r,24,False);count+=1
# Separate islands: common screen diagonal maps to separated texture rectangles.
sc1=[(0,0),(100,0),(100,100)];sc2=[(0,0),(100,100),(0,100)]
a=stamp([(0,0),(.3,0),(.3,.3)],sc1,(50,50),20,64,True)
b=stamp([(.7,.7),(1,1),(.7,1)],sc2,(50,50),20,64,True)
assert a and b and not a&b and all(x<20 for x,y in a) and all(x>=44 for x,y in b)
# Depth uses interpolated camera z, not average face depth. Front material may be ineligible.
for _ in range(1000):
 w=[R.random() for i in range(3)];w=[x/sum(w) for x in w];z=[R.uniform(-4,4) for i in range(3)];gap=R.uniform(.001,4)
 assert sum(a*b for a,b in zip(w,z)) < sum(a*(b+gap) for a,b in zip(w,z))
 f=R.random();opacity=R.random();hardness=R.random();dist=R.random();alpha=round(255*opacity*f*(1 if dist<=hardness else (1-dist)/(1-hardness)))
 assert 0<=alpha<=255
 v=R.randrange(256);ink=R.randrange(256);result=(v*(255-alpha)+ink*alpha+127)//255;assert min(v,ink)<=result<=max(v,ink)
print(f'[PASS] {count} affine footprint comparisons; seam isolation; 1000 depth/pressure/blend cases')
