"""Static smart object connections; independent byte-identity fixtures, not native tests."""
from pathlib import Path
import hashlib, tempfile, shutil
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/lib.rs':['mod photo_smart;','PhotoSmartEdit{','ExportPhotoSmart{','photo_smart::edit(&mut p','photo_smart::export(&self.project','photo_smart::validate(a)?','smart object revision changed'],
 'Core/avs_core/src/photo_smart.rs':['Sha256::digest(&bytes)','original.sha256==r.sha256','old.width==r.width&&old.height==r.height','a.id=p.id("asset")?','p.nodes.insert(at+1,n)','create_new(true)','embedded smart object content changed','photo_effect::require_flat(&a)?','fn checked','fn detach','"to_layers"','"reset"','n.transform_keys.is_empty()','opacity:t.opacity,blend:t.blend','embedded_copy_replace_export_undo'],
 'Core/avs_core/src/photo_effect.rs':['crate::photo_smart::require_flat(a)?','crate::photo_smart::require_flat(&a)?'],
 'Flutter/lib/main.dart':['smartAction:photoSmartAction','input.openRead()','exportPhotoSmart(id,out,revision)','rasterControls.projectEpoch==epoch','photo_smart_edit','if(!registered&&await dir.exists())'],
 'Flutter/lib/raster_docks.dart':["'photo_smart':a['legacy']['photo_smart_v1']","layer?['photo_smart']==null","choice.startsWith('smart_')","photoSmartAllowed(layer,entry.$1)",'埋め込みスマートオブジェクト'],
 'Flutter/lib/photocraft_chrome.dart':['photoSmartMenu','スマートオブジェクト','b.smartAction!'],
 'Flutter/lib/project_session.dart':['Json exportPhotoSmart','export_photo_smart'],
 'Flutter/lib/raster_bindings.dart':['this.smartAction'],
}
for p,terms in checks.items():
 s=(ROOT/p).read_text()
 for term in terms:assert term in s,(p,term)
print('[PASS]',sum(map(len,checks.values())),'static wiring assertions')
from PIL import Image
with tempfile.TemporaryDirectory() as d:
 p=Path(d);source=p/'source.png';embedded=p/'embedded.png';replacement=p/'replacement.png';export=p/'export.png'
 Image.new('RGBA',(4,3),(10,20,30,128)).save(source);shutil.copyfile(source,embedded)
 digest=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
 initial=digest(source);assert digest(embedded)==initial
 Image.new('RGBA',(4,3),(30,40,50,255)).save(replacement)
 shutil.copyfile(replacement,export);assert digest(export)==digest(replacement)!=initial
 assert digest(embedded)==initial and digest(source)==initial
 with Image.open(replacement) as im:assert im.size==(4,3) and im.getpixel((0,0))==(30,40,50,255)
 print('[PASS] independent PNG byte identity, replacement and export fixture')
