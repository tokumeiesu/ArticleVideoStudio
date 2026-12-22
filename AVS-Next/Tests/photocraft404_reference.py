"""Static wiring and independent mask sampling/transform reference; no SDK execution."""
from pathlib import Path
import math,random,struct
root=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['MASK_W:u32=128','MASK_H:u32=72','pub struct Mask','pub fn parse_masked','mask.validate()?','noncanonical adjustment mask','pub fn set_mask','map(Mask::suffix)','embedded_mask_canonical_and_copy_on_write404'],
 'Core/avs_core/src/lib.rs':['SetPhotoAdjustmentMask','photo_adjustment::set_mask','expected_revision==self.revision'],
 'Core/avs_core/src/gpu.rs':['parse_masked(&layer.path)','adjustment grayscale mask','layer.transform.x.to_le_bytes()','layer.transform.y.to_le_bytes()','3+m.density','mask_buffer.as_ref().unwrap_or(&canvas.dest)','masked_adjustment_preserves_black_half_and_outside_scope'],
 'Core/avs_core/src/gpu_composite.wgsl':['fn adjustment_mask404','fn mask_gray404','bitcast<f32>(p.blend_flags.y)','p.blend_flags.w-3u','mix(1.0,coverage,density)','mix(rgb,corrected,weight)'],
 'Flutter/lib/photocraft_document_adjustment.dart':['class PhotoAdjustmentMask','set_photo_adjustment_mask','PhotoAdjustmentMask.white','density>0','PointerDownEvent','onPointerCancel','LogicalKeyboardKey.keyX','before=Uint8List.fromList','pixels.fillRange'],
 'Flutter/lib/image_canvas.dart':['shader.setFloat(9','shader.setFloat(10','shader.setImageSampler(1','mask!.toImage()'],
 'Tools/photo_tone402_source.frag':['uniform sampler2D uMask','uMaskDensity','uOpacity*mask404','texture(uMask,a)'],
 'Flutter/lib/raster_docks.dart':['adjustmentMaskMenu','PhotoAdjustmentMaskThumbnail','editPhotoAdjustmentMask','マスクオプション…'],
 'Flutter/lib/photocraft_chrome.dart':['調整レイヤーマスクを追加・編集'],
 'Flutter/test/photo_adjustment_mask404_test.dart':['masked invert adjusts white half only'],
}
for f,terms in checks.items():
 t=(root/f).read_text()
 for v in terms:assert v in t,(f,v)
print('[PASS]',sum(map(len,checks.values())),'static connections')
# Exact canonical hex round trip and bounds; all eight-bit values preserved.
r=random.Random(404);w,h=128,72
for _ in range(100):
 raw=r.randbytes(w*h);hex_=raw.hex();assert len(hex_)==18432 and bytes.fromhex(hex_)==raw
 assert len('avs-photo-adjustment://invert/0/0/mask/1/100/'+hex_)<32768
# Compare analytic inverse to transformed local position at different canvas sizes.
for _ in range(1000):
 W,H=r.randint(32,8192),r.randint(32,4320);fit=min(W/w,H/h);angle=r.uniform(-math.pi,math.pi);c,s=math.cos(angle),math.sin(angle);scale=r.uniform(.1,10);ox,oy=r.uniform(-1,1),r.uniform(-1,1);x,y=r.uniform(0,w),r.uniform(0,h)
 dx,dy=(x-w/2)*scale*fit,(y-h/2)*scale*fit
 px,py=W*(.5+ox)+c*dx-s*dy,H*(.5+oy)+s*dx+c*dy
 X,Y=px-W*(.5+ox),py-H*(.5+oy)
 xx,yy=(c*X+s*Y)/(scale*fit)+w/2,(-s*X+c*Y)/(scale*fit)+h/2
 assert abs(x-xx)<1e-8 and abs(y-yy)<1e-8
# Bilinear interpolation and mask opacity preserve alpha, black at full density is identity.
for _ in range(1000):
 a,b,c,d=[r.randrange(256)/255 for i in range(4)];x,y=r.random(),r.random();density,opacity,alpha=r.random(),r.random(),r.random();rgb=r.random();corrected=1-rgb
 mix=lambda a,b,t:a+(b-a)*t
 coverage=mix(mix(a,b,x),mix(c,d,x),y);expected=a*(1-x)*(1-y)+b*x*(1-y)+c*(1-x)*y+d*x*y
 assert math.isclose(coverage,expected,abs_tol=1e-12)
 weight=opacity*mix(1,coverage,density);out=mix(rgb,corrected,weight)*alpha
 assert 0<=out<=alpha+1e-12 and mix(1,0,1)==0 and mix(1,coverage,0)==1
 assert math.isclose(out,rgb*alpha*(1-weight)+corrected*alpha*weight,abs_tol=1e-12)
print('[PASS] 100 mask round trips, 1000 inverse placements, 1000 bilinear/density/alpha cases')
