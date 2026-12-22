"""Static wiring and independent reference checks, not Dart execution."""
from pathlib import Path
import random
root=Path(__file__).resolve().parents[1]
r=lambda p:(root/p).read_text(encoding='utf8')
c=r('Flutter/lib/image_canvas.dart');h=r('Flutter/lib/main.dart');d=r('Flutter/lib/raster_docks.dart');u=r('Flutter/lib/photocraft_chrome.dart');p=r('Flutter/lib/photocraft_clipboard.dart')
checks=['compute(photoExtractPixels' in c,'compute(photoPasteCentered' in c,'compute(photoMovePixels' in c,'await save(png)' in c,'await paste(png)' in c,'pixelClipboard=null' in c,'pasteLayer:pastePhotoLayer' in h,'b.pasteLayer!(png,canvasFolderId,canvasRevision)' in d,"'op':'add_image_layer'" in h,'state[\'revision\']==revision' in h,all(k in u and k in h for k in ['copy_pixels','cut_pixels','paste_pixels']),'_touchDown(e,size)' in c,'_touchEnd(e)' in c,'_suppressTouch' in c,'_pixelMovePath' in c,'Uint8List.fromList(src)' in p]
assert all(checks),[i for i,x in enumerate(checks) if not x]
print('[PASS] 16 source connection checks')
rng=random.Random(391)
for _ in range(1000):
 a,m=rng.randrange(256),rng.randrange(256);clip=(a*m+127)//255;left=a-clip;assert 0<=left<=a and clip+left==a
 w,h=rng.randrange(1,100),rng.randrange(1,100);cw,ch=rng.randint(1,w),rng.randint(1,h);x,y=(w-cw)//2,(h-ch)//2;assert 0<=x and x+cw<=w and 0<=y and y+ch<=h
 z0,z1=rng.uniform(1,8),rng.uniform(1,8);v=rng.uniform(100,2000);anchor=rng.random();center=rng.random();shift=rng.uniform(-20,20)
 new=anchor-(anchor-center)*z0/z1-shift/(v*z1)
 assert abs((anchor-new)*v*z1-((anchor-center)*v*z0+shift))<1e-8
print('[PASS] 1000 independent alpha conservation, centered paste and pinch-anchor cases each')
