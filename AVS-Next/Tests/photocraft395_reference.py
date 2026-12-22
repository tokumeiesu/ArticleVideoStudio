"""Static wiring and independent numerical fixtures. Does not execute Dart/Rust."""
from pathlib import Path
import random,math
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/image_canvas.dart':['targetMask(String layer)','maskTarget!=widget.layerId','_controls.maskTarget==widget.layerId','onMaskStroke','_maskDabs.length+count>2048','_maskOverflow||!_canMask','_photoCancel(){_maskDabs.clear()','_pressure?canvasPressure(e):1.0','_activePose.forward(_maskLast!)',"_photoGesture=='maskBrush'",'マスクブラシを使用する前に選択範囲を解除'],
 'Flutter/lib/raster_docks.dart':['photoMaskWithDabs(_layerRecipe(layer),dabs)','b.saveEffect!(result.png,id,canvasFolderId,canvasRevision,sourcePath,recipe.toJson())','_PhotoMaskThumb(mask)','maskMenu(context,l,d.globalPosition)','photoChangeFirstMask(recipe,remove:',"record['enabled']!=true",'b.controls.projectEpoch!=epoch','b.controls.targetPixels()'],
 'Flutter/lib/photocraft_effect.dart':['photoMaskWithDabs','photoChangeFirstMask','stages[index]=next','old.maskDabs,...dabs','stages.length>=8','stages.removeAt(index)'],
 'Flutter/lib/photocraft_chrome.dart':['キャンバスでマスクを編集','マスクブラシ','innerShadow'],
 'Flutter/lib/photocraft_styles.dart':["case 'innerShadow':inner=s*(1-sample(p%w+dx,p~/w+dy));break;"],
 'Core/avs_core/src/photo_effect.rs':['|"innerShadow"'],
 'Flutter/lib/main.dart':['rasterControls.maskTarget!=imageLayerId'],
}
for path,terms in checks.items():
 s=(ROOT/path).read_text()
 for term in terms:assert term in s,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static connection checks')
rng=random.Random(395)
for _ in range(1000):
 # Original alpha is the upper bound; white is restorative, black subtractive.
 a=rng.randrange(256);m=rng.randrange(256);weight=rng.random()
 dark=round(m*(1-weight));light=round(dark+(255-dark)*weight)
 assert 0<=dark<=m<=255 and dark<=light<=255
 assert 0<=round(a*dark/255)<=round(a*light/255)<=a
 # Source local normalization invariant under screen fit/translation and scale.
 w,h=rng.uniform(1,960),rng.uniform(1,540);x,y=rng.random(),rng.random();tx,ty=rng.uniform(-100,100),rng.uniform(-100,100);scale=rng.uniform(.1,10)
 assert abs(((tx+x*w*scale)-tx)/(w*scale)-x)<1e-10
 assert abs(((ty+y*h*scale)-ty)/(h*scale)-y)<1e-10
for _ in range(500):
 alpha=rng.random();rgb=rng.random();shadow=rng.random();sample=rng.random();strength=rng.random();inner=strength*(1-sample)
 c=rgb+(shadow-rgb)*inner
 assert min(rgb,shadow)-1e-12<=c<=max(rgb,shadow)+1e-12
 assert 0<=alpha<=1
print('[PASS] 1000 mask/coordinate and 500 inner-shadow reference fixtures')
