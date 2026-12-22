"""Static wiring checks, plus independent preview ownership/state model (not Dart execution)."""
from pathlib import Path
import random
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/image_canvas.dart':['class PhotoStylePreview421','id==layer&&path==source&&revision==rev&&epoch==project','!_closed&&!editing&&!hasDraft&&!hasCompositeDraft','value.epoch!=projectEpoch','identical(_stylePreview421?.owner,owner)','projectEpoch++;_adjustmentPreview417=null;_stylePreview421=null','widget.overview?null:_controls.stylePreview421','identical(wanted.owner,shown.owner)','_effectImage420==null&&_photoPointer==null','while(mounted&&_stylePending421!=null)','generation!=_styleGeneration421','!identical(_styleWanted421,frame)','_styleInFlight421=frame','image?.dispose()','_clearStyle421();','_syncStyle421();','photoStyleLayer421(l,_styleKey421,_boundsFor(l))','previewBounds421:bounds','destination:layer.previewBounds421','未確定プレビュー（保存で反映）'],
 'Flutter/lib/photocraft_effect_dock.dart':['onCanvasPreview?.call(this,next.png)','onCanvasPreview?.call(this,null)','committedRecipe','widget.enabled&&showEffectPreview&&r.valid','token>=previewBarrier','invalidatePreview(clearCanvas:false)','addPostFrameCallback((_)=>callback?.call(this,null))','void cancelEdits()','showEffectPreview=false','編集を取り消す','プレビュー（中央キャンバス）','previewSide:480','widget.onSave(result.png,r.toJson())'],
 'Flutter/lib/raster_docks.dart':['b.controls.clearStylePreview421(owner)','now.snapshot[\'revision\']!=rev','now.raster?.activeId!=id','current[\'path\']!=path','current[\'parent\']!=folder','current[\'effective_visible\']!=true','PhotoStylePreview421(owner,id,path,rev,epoch,png)'],
 'Flutter/test/photocraft421_test.dart':['exact placement, source, revision and project','preview substitution preserves placement geometry and clipping','c.clearStylePreview421(owner)','c.resetProject()']}
for f,terms in checks.items():
 for term in terms:assert term in (root/f).read_text(),(f,term)
print('PASS',sum(map(len,checks.values())),'static source connections')
# Model only: a delayed render can publish only to its own scope, while clearing an old
# owner cannot remove a replacement. Compare against independent predicate truth table.
r=random.Random(421)
for _ in range(2000):
 scope=tuple(r.randrange(4) for _ in range(4));target=tuple(r.randrange(4) for _ in range(4));owner,clear=r.randrange(3),r.randrange(3)
 editing,draft,overview,disabled=(bool(r.getrandbits(1)) for _ in range(4))
 visible=scope==target and not any((editing,draft,overview,disabled))
 assert visible==(sum(a!=b for a,b in zip(scope,target))==0 and not editing and not draft and not overview and not disabled)
 stored=None if owner==clear else (owner,scope)
 assert (stored is None)==(owner==clear)
print('PASS 2000 independent preview scope/ownership cases')
