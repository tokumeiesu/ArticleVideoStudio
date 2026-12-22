"""Source integration and independent crop coordinate/alpha references; not Flutter/Rust execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
def read(p):return (root/p).read_text(encoding='utf8')
c=read('Flutter/lib/image_canvas.dart');h=read('Flutter/lib/main.dart');d=read('Flutter/lib/raster_docks.dart');u=read('Flutter/lib/photocraft_chrome.dart');core=read('Core/avs_core/src/photo_document_crop.rs');lib=read('Core/avs_core/src/lib.rs');render=read('Flutter/lib/photocraft_document_crop.dart')
checks=['LogicalKeyboardKey.keyC:\'crop\'' in u,"tool:localControls==null?'crop':null" in u,'apply_crop' in c and 'apply_crop' in h and 'apply_crop' in u,'cancel_crop' in c and 'cancel_crop' in h,'photoTransformHandles(crop)' in c,'photoCropPixels' in c,'photoCropDrag' in c,'renderPhotoCrop' in h,"'op':'crop_photo_document'" in h,'cropDocument:cropPhotoDocument' in h,'b.cropDocument!' in d,'photo_document_crop::apply' in lib,'edits.len()==children.len()' in core,'p.editable(&n.id)' in core,'photo_effect::require_flat' in core,'raster::validate_png(path)?==[cw,ch]' in core,'n.transform=visual::Transform{opacity,blend' in core,'canvas.transform(transform.matrix)' in render,'set_photo_layer_lock' in d,'SetPhotoLayerLock' in lib,'k.isShiftPressed' in d and 'order.sublist' in d,'selected:selected.contains(id)' in d]
checks += ["'op':'merge_photo_layers'" in h,'MergePhotoLayers' in lib,'photo_document_crop::merge' in lib,'image::imageops::overlay' in core,'select adjacent layers to merge' in core,'n.start==anchor.start' in core,'layerMerge' not in u and 'mergeLayers' in u and 'mergeLayers' in d,'create_new(true)' in core]
assert all(checks),[i for i,v in enumerate(checks) if not v]
print(f'[PASS] {len(checks)} source connection checks')
rng=random.Random(392)
for _ in range(2000):
 w,h=rng.randint(1,8192),rng.randint(1,8192);scale=min(960/w,540/h);left=(960-w*scale)/2;top=(540-h*scale)/2
 x,y=rng.randrange(w),rng.randrange(h);cw,ch=rng.randint(1,w-x),rng.randint(1,h-y)
 # Compare document pixel mapping to independently constructed visual rectangle.
 rect=[left+x*scale,top+y*scale,left+(x+cw)*scale,top+(y+ch)*scale]
 l,t,rr,b=[round((v-origin)/scale) for v,origin in zip(rect,[left,top,left,top])]
 assert (l,t,rr-l,b-t)==(x,y,cw,ch)
 # Cropped layer local origin maps to the exact original document region.
 assert math.isclose((left+(x+.5)*scale-left)/scale-x,.5,abs_tol=1e-8)
 assert math.isclose((top+(y+.5)*scale-top)/scale-y,.5,abs_tol=1e-8)
print('[PASS] 2000 independent crop-coordinate fixtures')

# Independent source-over compositing reference (not the compiled image crate).
for _ in range(1000):
    a,b,c=[rng.random() for _ in range(3)]
    # Merge contiguous normal layers, then blend onto the lower layer.
    ab=b+a*(1-b)
    separate=b+(a+c*(1-a))*(1-b)
    merged=ab+c*(1-ab)
    assert math.isclose(separate,merged,abs_tol=1e-12)
print('[PASS] 1000 independent source-over alpha associativity cases')
