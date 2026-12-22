"""Static wiring and independent source-atop oracle, not runtime GPU or Dart execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
checks={
'Core/avs_core/src/photo_clip.rs':['photo_clip_base_v1','same_interval','clipping chain must be contiguous','release existing clipping chain first','p.editable(id)?','clipping:true','pub fn hidden','clipping_chain_scope_hidden_release_and_history'],
'Core/avs_core/src/lib.rs':['SetPhotoClipping','photo_clip::validate(self)?','photo_clip::set(&mut p','clipping revision changed'],
'Core/avs_core/src/photo_group.rs':['pub clipping:bool','invalid clipping scope'],
'Core/avs_core/src/preview.rs':['photo_clip::hidden(project,n)','photo_clip::scope(project,v.id)','v.group_scopes.push(scope)'],
'Core/avs_core/src/gpu.rs':['invalid clipping raster chain','s.clipping)&&common==scopes.len()','if clipped{uniform[56..60]','clipped_layers_preserve_base_alpha_and_outside'],
'Core/avs_core/src/gpu_composite.wgsl':['p.blend_flags.z == 1u','p.blend_flags.z == 2u','source_premul*bg.a,bg.a'],
'Core/avs_core/src/photo_psd.rs':['release clipping chains before this operation'],
'Core/avs_core/src/photo_document_crop.rs':['release clipping chains before this operation'],
'Flutter/lib/raster_docks.dart':['photoCanClip','canvas_clipped','canvas_clip_base','togglePhotoClip','下のレイヤーにクリップ','TextDecoration.underline','HardwareKeyboard.instance.isAltPressed'],
'Flutter/lib/image_canvas.dart':['this.clipped=false','clipped:l.clipped','BlendMode.srcATop','layer.clipped'],
'Flutter/lib/photocraft_chrome.dart':['クリッピングマスクを作成','togglePhotoClip'],
'Flutter/lib/main.dart':['set_photo_clipping','ctrl&&k.isAltPressed&&!k.isShiftPressed&&key==LogicalKeyboardKey.keyG'],
'Flutter/test/photo_clipping405_test.dart':['clipping raster preserves base alpha and outside']}
for f,terms in checks.items():
 s=(root/f).read_text();assert all(t in s for t in terms),(f,[t for t in terms if t not in s])
print('[PASS]',sum(map(len,checks.values())),'static connections')
r=random.Random(405)
for _ in range(1500):
 a=r.random();b=[r.random() for _ in range(3)];p=[x*a for x in b]
 for _ in range(r.randrange(1,7)):
  alpha=r.random();color=[r.random() for _ in range(3)];opacity=r.random();s=alpha*opacity
  p=[x*(1-s)+y*s*a for x,y in zip(p,color)]
  b=[x*(1-s)+y*s for x,y in zip(b,color)]
  assert all(math.isclose(x,y*a,abs_tol=1e-12) and 0<=x<=a+1e-12 for x,y in zip(p,b))
 outside=[r.random() for _ in range(3)];actual=[x+y*(1-a) for x,y in zip(p,outside)]
 assert all(math.isclose(x,y*a+z*(1-a),abs_tol=1e-12) for x,y,z in zip(actual,b,outside))
print('[PASS] 1500 multi-layer alpha-preservation and outside-composite cases')
