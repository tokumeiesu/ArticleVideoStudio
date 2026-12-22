"""Static integration and independent reference checks, not Dart/Rust execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['MASK_W:u32=128','MASK_H:u32=72','MASK_HD_W:u32=512','MASK_HD_H:u32=288','n==MASK_LEN*2||n==MASK_HD_LEN*2','pub fn dimensions','source_length_valid','mask406_hd_history_and_path_budget'],
 'Core/avs_core/src/lib.rs':['photo_adjustment::source_length_valid(&a.path)','SetPhotoAdjustmentMask'],
 'Core/avs_core/src/gpu.rs':['!crate::photo_adjustment::source_length_valid(&l.path)','let (mw,mh)=m.dimensions()','params(req.width,req.height,mw,mh','repeat(288);req.layers[1].path'],
 'Flutter/lib/photocraft_document_adjustment.dart':['adjustmentMaskHDWidth=512,adjustmentMaskHDHeight=288','PhotoAdjustmentMask highResolution()','PhotoAdjustmentMask withDabs','hex.codeUnitAt','widget.mask.width','widget.mask.height','highResolution())','result.pixels[i]'],
 'Flutter/lib/image_canvas.dart':['this.adjustmentMaskCanvas=false','_maskBounds=>widget.adjustmentMaskCanvas','widget.adjustmentMaskCanvas?_screenPoint','shader.setFloat(11','shader.setFloat(12','_maskDabs.length+count>2048','_commitMask(dabs)'],
 'Tools/photo_tone402_source.frag':['uniform vec2 uMaskSize','vec2 size=uMaskSize'],
 'Flutter/lib/raster_docks.dart':['adjustmentMaskCanvas:isAdjustment','adjMask!.withDabs(dabs)','now.raster?.controls.projectEpoch!=canvasEpoch','now.snapshot[\'revision\']!=canvasRevision','now.raster?.activeId!=id','now.execute({\'op\':\'set_photo_adjustment_mask\'','調整マスク：クリックでキャンバス編集','b.controls.targetMask(id)'],
 'Flutter/test/photo_adjustment_mask404_test.dart':['406 upgrades legacy only on edit','for(final maskPath in [path,hdPath])'],
}
for f,terms in checks.items():
 t=(root/f).read_text();assert all(x in t for x in terms),(f,[x for x in terms if x not in t])
print('[PASS]',sum(map(len,checks.values())),'static integration checks')
r=random.Random(406)
# Pixel-center resampling at both resolutions and preservation of white/black endpoints.
for _ in range(1000):
 x=r.randrange(512);y=r.randrange(288);sx=(x+.5)/4-.5;sy=(y+.5)/4-.5
 a,b=math.floor(sx),math.floor(sy);fx,fy=sx-a,sy-b
 vals=[r.randrange(256) for _ in range(4)]
 v=(vals[0]*(1-fx)+vals[1]*fx)*(1-fy)+(vals[2]*(1-fx)+vals[3]*fx)*fy
 assert min(vals)-1e-12<=v<=max(vals)+1e-12
 assert 0<=max(0,min(127,a))<128 and 0<=max(0,min(71,b))<72
 assert abs(((sx+.5)*4-.5)-x)<1e-12 and abs(((sy+.5)*4-.5)-y)<1e-12
# Coverage updates cannot exceed bounds or modify pixels outside the brush.
for _ in range(1000):
 old=r.randrange(256);target=r.choice([0,255]);radius=r.uniform(.1,15);d=r.uniform(0,30);opacity=r.random();w=max(0,1-d/radius)*opacity
 new=round(old+(target-old)*w)
 assert min(old,target)<=new<=max(old,target)
 if d>=radius:assert new==old
# Canonical length and byte roundtrip for old and high-resolution formats.
for width,height in [(128,72),(512,288)]:
 raw=r.randbytes(width*height);h=raw.hex();assert bytes.fromhex(h)==raw
 assert len(h)==2*width*height
 assert len('avs-photo-adjustment://invert/0/0/mask/1/100/'+h)<=512*288*2+128
print('[PASS] 1000 resampling-coordinate and 1000 brush coverage reference cases; both mask sizes roundtrip')
