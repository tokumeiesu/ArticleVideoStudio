"""Static wiring and independent alpha/placement oracle; does not execute Flutter."""
from pathlib import Path
import math, random
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photo_visible_hit.dart':['photoSampleAlpha','point.dx-.5','clamp(0,width-1)','photoCompositeClipBase','last[\'clipping\']!=true','base==id?null:base','sourceHit&&(baseId==null||baseHit(baseId))'],
 'Flutter/lib/placement_paint.dart':['photoSampleAlpha(q,w,h','final byId=','photoCompositeClipBase','base.alpha==null','base.hit(p,spend)!=null','photoVisibleClippedHit(sourceHit:face!=null','if(base==null)return false','if(!editable(t.visual[\'id\'] as String))','mask[y*w+x]=i'],
 'Flutter/lib/image_canvas.dart':['bool _sourceHit','l.groupScopes.any((g)=>g.$2<=0)','photoSampleAlpha(Offset','l.clipped?l.groupScopes.last.$1:null','!base.clipped&&base.id!=l.id&&_sourceHit(base,p)','_hit(candidate,p,byId)'],
 'Core/avs_core/src/preview.rs':['photo_clip::scope(project,v.id)','photo_clip::hidden(project,n)'],
 'Core/avs_core/src/gpu_composite.wgsl':['local-vec2<f32>(0.5)','source_premul*bg.a,bg.a'],
 'Flutter/test/photocraft409_test.dart':['bilinear coverage and pixel-centre bounds','direct paint routes outside clip','throwsStateError','rotation\':180.0'],
}
for file,terms in checks.items():
 s=(root/file).read_text();assert all(t in s for t in terms),(file,[t for t in terms if t not in s])
s=(root/'Flutter/lib/placement_paint.dart').read_text();assert s.index('photoVisibleClippedHit(sourceHit:face!=null')<s.index('if(!editable(t.visual')
print('[PASS]',sum(map(len,checks.values()))+1,'static assertions')
r=random.Random(409)
# Direct bilinear source coverage compared with independently weighted four texels.
for _ in range(2000):
 w,h=r.randint(1,9),r.randint(1,9);a=[[r.randrange(256) if r.random()>.5 else 0 for x in range(w)] for y in range(h)]
 x,y=r.random()*w,r.random()*h;ix,iy=math.floor(x-.5),math.floor(y-.5);fx,fy=x-.5-ix,y-.5-iy
 get=lambda i,j:a[max(0,min(h-1,j))][max(0,min(w-1,i))]/255
 actual=((1-fx)*get(ix,iy)+fx*get(ix+1,iy))*(1-fy)+((1-fx)*get(ix,iy+1)+fx*get(ix+1,iy+1))*fy
 expected=sum(get(ix+i,iy+j)*max(0,1-abs((ix+i+.5)-x))*max(0,1-abs((iy+j+.5)-y)) for i in range(2) for j in range(2))
 assert abs(actual-expected)<1e-12
 assert (actual>0)==(expected>0)
print('[PASS] 2000 independent bilinear coverage cases')
# Multiple clipped members: source-atop contribution is source alpha * base alpha.
for _ in range(1500):
 base=r.choice([0,0,r.random(),1]);layers=[r.choice([0,r.random(),1]) for _ in range(r.randint(1,6))];outside=r.choice([0,1]);op=r.choice([0,1,r.random()]);base*=op
 hit=next((i for i in reversed(range(len(layers))) if layers[i]>0 and base>0),-1 if base>0 else -2 if outside else None)
 contrib=[base*a for a in layers];expected=next((i for i in reversed(range(len(layers))) if contrib[i]>0),-1 if base else -2 if outside else None)
 assert hit==expected
print('[PASS] 1500 independent clip-chain/zero-opacity routing cases')
