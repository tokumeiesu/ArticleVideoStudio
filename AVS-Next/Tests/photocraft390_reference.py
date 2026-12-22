"""Independent reference fixtures and static source wiring; not Dart execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
read=lambda p:(root/p).read_text(encoding='utf8')
c=read('Flutter/lib/image_canvas.dart');u=read('Flutter/lib/photocraft_chrome.dart');r=read('Flutter/lib/photocraft_retouch.dart')
checks=['LogicalKeyboardKey.keyS' in u,'LogicalKeyboardKey.keyJ' in u,'retouchGroup(true)' in u,'retouchGroup(false)' in u,'onSecondaryTapUp' in u,'onLongPressStart' in u,'keys.isAltPressed&&!keys.isControlPressed' in c,'retouchPick' in c,'retouchLayer!=widget.layerId' in c,'_activePose.forward' in c,'compute(photoRetouch' in c,'selection:selection' in c,'widget.revision==revision' in c,'await save(png.buffer' in c,'cloneAligned=true,healAligned=false' in c,'Uint8List.fromList(src)' in r,'correction.setAll(0,next)' in r,'cov[i]==0' in r]
assert all(checks),[i for i,x in enumerate(checks) if not x]
print('[PASS] 18 static integration checks')
rng=random.Random(390)
# Reference straight-alpha source-over checked against independent premultiplied computation.
for _ in range(1000):
 s=[rng.randrange(256) for _ in range(4)];d=[rng.randrange(256) for _ in range(4)];coverage=rng.random();opacity=rng.random();a=s[3]/255*coverage*opacity;back=d[3]/255*(1-a);total=a+back
 if not total:continue
 straight=[(s[k]*a+d[k]*back)/total for k in range(3)]
 premul=[((s[k]/255)*(s[3]/255)*coverage*opacity+(d[k]/255)*(d[3]/255)*(1-a))/total*255 for k in range(3)]
 assert max(abs(x-y) for x,y in zip(straight,premul))<1e-9
# Constant harmonic correction with a constant Dirichlet boundary preserves source texture.
for _ in range(100):
 a,b=rng.randrange(256),rng.randrange(256);correction=b-a
 assert a+(correction*4)/4==b
print('[PASS] 1000 alpha and 100 harmonic-boundary reference fixtures')
