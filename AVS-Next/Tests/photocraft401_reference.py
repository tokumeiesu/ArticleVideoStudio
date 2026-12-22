"""Static wiring and independent matrix/premultiplied reference; not SDK execution."""
from pathlib import Path
import random,math
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['photo_adjustment','avs-photo-adjustment://','Recipe::parse','switch document to Normal','adjustment placement supports opacity only','p.nodes.insert(at','p.editable(id)','placement_order_edit_undo_and_scope'],
 'Core/avs_core/src/lib.rs':['CreatePhotoAdjustment','EditPhotoAdjustment','photo_adjustment::validate_asset','photo_adjustment::validate_node'],
 'Core/avs_core/src/preview.rs':['include_adjustments','plan_mode(project,tick,false,true)','plan_mode(project,tick,true,true)','v.group_scopes.iter().fold(n.transform.opacity'],
 'Core/avs_core/src/gpu.rs':['adjustment requires isolated group and no media source','recipe.shader_mode().to_le_bytes','adjust lower document composite','adjustment_changes_lower_group_not_outside_or_upper'],
 'Core/avs_core/src/gpu_composite.wgsl':['p.blend_flags.w == 2u','bg.rgb/bg.a','mix(rgb,corrected,p.rotation_fit.w)','*bg.a,bg.a'],
 'Core/avs_core/src/frame_sequence.rs':['crate::photo_adjustment::KIND'],
 'Flutter/lib/photocraft_document_adjustment.dart':['photoAdjustmentMenu','photoDocumentIsolated','create_photo_adjustment','edit_photo_adjustment','expected_revision','List<double> matrix'],
 'Flutter/lib/photocraft_chrome.dart':['新規調整レイヤー','editPhotoDocumentAdjustment'],
 'Flutter/lib/raster_docks.dart':['adjustment_edit','photoAdjustmentKind','調整レイヤー：ダブルクリック','独立調整レイヤー：下層合成に適用'],
 'Flutter/lib/image_canvas.dart':['!photoAdjustmentPath(l.path)','recipe.matrix(l.opacity)','drawRange(start,i,depth,canvas);canvas.restore();','drawRange(i+1,end,depth,canvas)' ],
 'Flutter/lib/raster_preview.dart':["v['kind']=='photo_adjustment'"],
 'Flutter/lib/live_output.dart':["v['kind']!='photo_adjustment'"],
 'Flutter/lib/live_recording.dart':["v['kind']!='photo_adjustment'"],
 'Flutter/lib/placement_paint.dart':["if(v['kind']=='photo_adjustment')continue;"]}
for p,terms in checks.items():
 text=(ROOT/p).read_text()
 for t in terms:assert t in text,(p,t)
print('[PASS]',sum(map(len,checks.values())),'static connections')
rng=random.Random(401); luma=(.2126,.7152,.0722)
clamp=lambda x:max(0,min(1,x))
for _ in range(1800):
 x=[rng.random() for _ in range(3)];alpha=rng.random();w=rng.random();a=rng.randint(-100,100);b=rng.randint(-50,100);mode=rng.randrange(3)
 if mode==0: direct=[(v-.5)*(1+b/100)+.5+a/255 for v in x];mat=[[((1+b/100) if i==j else 0) for j in range(3)] for i in range(3)];bias=a/255-.5*b/100
 elif mode==1:
  y=sum(i*j for i,j in zip(x,luma));direct=[y+(v-y)*(1+a/100) for v in x];mat=[[(1+a/100 if i==j else 0)-luma[j]*a/100 for j in range(3)] for i in range(3)];bias=0
 else:direct=[1-v for v in x];mat=[[-1 if i==j else 0 for j in range(3)] for i in range(3)];bias=1
 p=[clamp((1-w)*x[i]+w*direct[i])*alpha for i in range(3)]
 q=[clamp(sum(((1-w)*(i==j)+w*mat[i][j])*x[j] for j in range(3))+w*bias)*alpha for i in range(3)]
 assert all(math.isclose(i,j,abs_tol=1e-12) for i,j in zip(p,q));assert all(0<=v<=alpha for v in p)
print('[PASS] 1800 independent affine RGB, opacity and premultiplied alpha cases')
