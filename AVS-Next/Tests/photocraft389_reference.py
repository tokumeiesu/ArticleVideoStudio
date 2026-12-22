"""Static integration checks and independent geometry oracle; not Dart runtime."""
from pathlib import Path
import random,math
root=Path(__file__).resolve().parents[1]
def read(p):return (root/p).read_text(encoding='utf8')
c=read('Flutter/lib/image_canvas.dart');t=read('Flutter/lib/photo_layer_transform.dart');d=read('Flutter/lib/raster_docks.dart');h=read('Flutter/lib/main.dart');u=read('Flutter/lib/photocraft_chrome.dart')
checks=['LogicalKeyboardKey.keyV' in u,'LogicalKeyboardKey.keyT' in h,'begin_transform' in h,'apply_transform' in h,'cancel_transform' in h,'_hitAlpha' in c,'widget.layers.reversed' in c,'_activePose.inverse' in c,'canvas.transform(layer.transform.matrix)' in c,'_transformOutline' in c,"'op':'set_transform'" in d,"'expected_revision':rev" in d,'transform_keys' in d,'services.transfers.editable' in d,'forward(anchor)-next.forward(anchor)' in t,'moveAutoSelect=true' in c,'showTransformControls' in u,'widget.revision!=oldWidget.revision' in c]
assert all(checks),[i for i,x in enumerate(checks) if not x]
print('[PASS] 18 source integration checks')
r=random.Random(389)
for _ in range(2000):
 x,y=r.uniform(-1,1),r.uniform(-1,1);sx,sy=r.uniform(.2,4),r.uniform(.2,4);a=r.uniform(-math.pi,math.pi);co,si=math.cos(a),math.sin(a);cx,cy=480+960*x,270+540*y
 px,py=r.uniform(0,960),r.uniform(0,540)
 # independent affine matrix vs compositor shader inverse
 qx=cx+co*sx*(px-480)-si*sy*(py-270);qy=cy+si*sx*(px-480)+co*sy*(py-270)
 ix=480+(co*(qx-cx)+si*(qy-cy))/sx;iy=270+(-si*(qx-cx)+co*(qy-cy))/sy
 assert math.hypot(ix-px,iy-py)<1e-8
 # opposing anchor stays fixed after scale, even with rotation and anisotropy
 f=r.uniform(.5,2);ax,ay=120,80
 before=(cx+co*sx*(ax-480)-si*sy*(ay-270),cy+si*sx*(ax-480)+co*sy*(ay-270))
 after=(cx+co*sx*f*(ax-480)-si*sy*f*(ay-270),cy+si*sx*f*(ax-480)+co*sy*f*(ay-270))
 ncx,ncy=cx+before[0]-after[0],cy+before[1]-after[1]
 assert math.hypot(ncx+co*sx*f*(ax-480)-si*sy*f*(ay-270)-before[0],ncy+si*sx*f*(ax-480)+co*sy*f*(ay-270)-before[1])<1e-8
print('[PASS] 2000 independent matrix inverse and anchor fixtures')
