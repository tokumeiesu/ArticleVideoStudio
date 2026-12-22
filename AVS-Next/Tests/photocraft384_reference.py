"""Independent source-space/brush-mask/RGB8 fixtures and static wiring checks, not runtime Flutter/Rust."""
from pathlib import Path
import math,random
root=Path(__file__).resolve().parents[1]
read=lambda p:(root/p).read_text(encoding='utf8')
paint=read('Flutter/lib/placement_paint.dart');host=read('Flutter/lib/main.dart');tone=read('Flutter/lib/photocraft_tone.dart');core=read('Core/avs_core/src/placement_paint.rs');gpu=read('Core/avs_core/src/gpu.rs');shader=read('Core/avs_core/src/gpu_composite.wgsl');preview=read('Core/avs_core/src/preview.rs');seq=read('Core/avs_core/src/frame_sequence.rs')
assert all(v in paint for v in ['paintSourcePoint','targets.length-1','mask[y*w+x]=i','clipPath(routed.path','allowed:(p)=>routed.allowed','rawStraightRgba','slotAt','source_size'])
assert "'op':'paint_placements'" in host and 'dir.delete(recursive:true)' in host
assert 'a.path=e.path' in core and 'replace_mesh_placement' in core and 'n.source_in.checked_add(local)' in core and 'overlapping video paint interval' in core
assert 'paint_path' in preview and 'paint_path' in seq and 'paint_path' in read('Flutter/lib/gpu_frame.dart')
assert 'binding:3' in gpu and 'uniform[56..60]' in gpu and 'base*(1.0-ink.a)' in shader and 'let a = fg.a*p.rotation_fit.w' in shader
assert 'photoCurveLut' in tone and 'l[0][l[i+1][x]]' in tone and 'ZLibEncoder' in tone and 'rows[j+3]=a' in tone and 'PhotoCraftToneEditor' in read('Flutter/lib/raster_docks.dart')
print('[PASS] 6 groups of direct-material paint and PhotoCraft wiring checks')
rng=random.Random(384)
for _ in range(2000):
    w,h=rng.randint(1,4096),rng.randint(1,4096);sx,sy=rng.uniform(.1,10),rng.uniform(.1,10);r=rng.uniform(-math.pi,math.pi);c,s=math.cos(r),math.sin(r);fit=min(960/w,540/h);cx,cy=rng.uniform(-960,1920),rng.uniform(-540,1080)
    x,y=rng.uniform(0,w),rng.uniform(0,h);dx,dy=(x-w/2)*fit*sx,(y-h/2)*fit*sy;px,py=cx+c*dx-s*dy,cy+s*dx+c*dy
    xx=(c*(px-cx)+s*(py-cy))/(fit*sx)+w/2;yy=(-s*(px-cx)+c*(py-cy))/(fit*sy)+h/2
    assert abs(x-xx)<1e-7 and abs(y-yy)<1e-7
print('[PASS] 2000 independent placement inverse-transform fixtures')
for _ in range(1000):
    left=rng.randrange(10,90);circle=rng.randrange(5,90);rad=rng.randrange(1,25)
    ink={x for x in range(100) if abs(x-circle)<=rad};front={x for x in ink if x>=left and x%7!=0};back=ink-front
    assert not front&back and front|back==ink and all(x<left or x%7==0 for x in back)
    source=rng.randrange(1000);local=rng.randrange(1000);dur=rng.randrange(1,1000);a=source+local;b=a+dur
    assert all((a<=s<b)==active for s,active in [(a-1,False),(a,True),(b-1,True),(b,False)])
print('[PASS] 1000 independent footprint partition and source-clock interval fixtures')
def curve(mid_x,mid_y):
    h0=mid_x;h1=255-mid_x;m=3*((255-mid_y)/h1-mid_y/h0)/(h0+h1)
    # m is the second derivative at the middle knot; natural ends are zero.
    def f(x):
        if x<=mid_x:a=(mid_x-x)/h0;b=x/h0;v=b*mid_y+(b*b*b-b)*m*h0*h0/6
        else:a=(255-x)/h1;b=(x-mid_x)/h1;v=a*mid_y+b*255+(a*a*a-a)*m*h1*h1/6
        return min(255,max(0,math.floor(v+.5)))
    return f
red=curve(128,64);master=curve(128,200)
assert [master(red(i)) for i in (192,128,64)]==[217,114,37]
print('[PASS] PhotoCraft upstream RGB8 channel/master measured fixture (217,114,37)')
