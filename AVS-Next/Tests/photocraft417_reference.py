"""Source wiring and independent integer/brush reference checks, not Flutter execution."""
from pathlib import Path
from random import Random
from math import hypot, floor, ceil
from fractions import Fraction
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_document_adjustment.dart':['photoAdjustmentMaskGray417','weighted=30*','r==50&&q.isOdd','withMask(PhotoAdjustmentMask value)','mask:value,channels:channels,points:points,selective:selective,lookup:lookup','previewSignature417','previewOpen=false;b.controls.clearAdjustmentPreview417','barrierColor:onPreview==null?null:Colors.black26','now.raster?.controls.projectEpoch!=previewEpoch','onPreview:onPreview','points:[for(final p in points)List<int>.of(p)]','selective:[for(final row in rows)List<int>.of(row)]','channels:v.$3==null?null:List.of(v.$3!)'],
 'Flutter/lib/image_canvas.dart':['final PhotoDocumentAdjustment? adjustmentOverride','adjustmentOverride??PhotoDocumentAdjustment.parse(path)','adjustmentOverride:_maskPreview','final recipe=l.adjustment','l.adjustment?.nonlinear==true','final first=_maskDabs.length','recipe.mask!.withDabs(_maskDabs.sublist(first))','widget.adjustmentMaskCanvas?photoAdjustmentMaskGray417','_maskOverflow=true;_maskPreview=null','_photoCancel(){_maskDabs.clear();_maskPreview=null','_maskDabs.clear();_maskPreview=null;_maskLast=null','widget.onMaskStroke==null||artworkChanged','cancel_mask','_commitMask(dabs)','setAdjustmentPreview417','clearAdjustmentPreview417','p.revision==revision&&p.epoch==projectEpoch','p.signature==signature','projectEpoch++;_adjustmentPreview417=null','adjustmentOverride:_controls.adjustmentPreview417(l.id,widget.revision)'],
 'Flutter/lib/raster_docks.dart':['adjMask!.withDabs(dabs)','set_photo_adjustment_mask','描画中にプレビュー','now.snapshot[\'revision\']!=canvasRevision'],
 'Flutter/lib/photocraft_cube415.dart':['ValueChanged<CubeSettings415>? onPreview','if(mounted)widget.onPreview?.call(draft)'],
 'Flutter/lib/main.dart':["key==LogicalKeyboardKey.escape&&c.can('cancel_mask')"],
 'Flutter/test/photocraft417_test.dart':['incremental mask preview equals whole committed stroke','live mask override renders identically','expect(during,after)','expect(cancel,before)','modal settings preview scoped by revision, epoch and owner','settings override matches committed recipe']}
for file,terms in checks.items():
 s=(root/file).read_text()
 for term in terms:assert term in s,(file,term)
print('[PASS]',sum(map(len,checks.values())),'static connection checks')
rng=Random(417)
for i in range(1000):
 r,g,b=(rng.randrange(256) for _ in range(3));n=30*r+59*g+11*b;q,m=divmod(n,100)
 actual=q+(m>50 or (m==50 and q%2==1))
 assert actual==round(Fraction(n,100)) and min(r,g,b)<=actual<=max(r,g,b)
for rgb,expected in [((255,0,0),76),((0,200,0),118),((0,0,255),28)]:assert round(Fraction(sum(a*b for a,b in zip(rgb,(30,59,11))),100))==expected
print('[PASS] 1000 grayscale oracle cases and 3 reference samples')
# Brush reference at 512x288; compare batching via copies with a single pass and verify original untouched.
w,h=512,288
original=bytes([255])*(w*h)
def brush(pixels,dabs):
 p=bytearray(pixels)
 for x,y,r,opacity,value in dabs:
  cx,cy,r=x*w,y*h,r*min(w,h)
  for iy in range(max(0,floor(cy-r)),min(h-1,ceil(cy+r))+1):
   for ix in range(max(0,floor(cx-r)),min(w-1,ceil(cx+r))+1):
    d=hypot(ix+.5-cx,iy+.5-cy)
    if d<r:
     i=iy*w+ix;p[i]=floor(p[i]+(value*255-p[i])*(1-d/r)*opacity+.5)
 return bytes(p)
for _ in range(100):
 x,y=rng.random(),rng.random();dabs=[(min(.999,x+i*.001),y,rng.uniform(.001,.05),rng.random(),rng.randrange(256)/255) for i in range(10)]
 result=original
 for dab in dabs:result=brush(result,[dab])
 assert result==brush(original,dabs)
 assert original==bytes([255])*(w*h)
print('[PASS] 100 ten-dab incremental/full-stroke parity cases; original preserved')
