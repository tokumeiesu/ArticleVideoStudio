"""Static source wiring and independent file-transaction fixtures (not Dart/Rust execution)."""
from pathlib import Path
import tempfile, hashlib, shutil
from PIL import Image
root=Path(__file__).resolve().parents[1]
checks={
'Flutter/lib/main.dart':["if(action=='edit')",'Directory.systemTemp.createTemp','session!.exportPhotoSmart(id,source,revision)','editPhotoSmartContents(context','File(result).copy','親の編集対象が変更されたため反映できません',"'action':'replace','path':output.path,'expected_revision':revision",'if(await temp.exists())await temp.delete(recursive:true)','if(result==null)return;'],
'Flutter/lib/photocraft_smart_contents.dart':['class PhotoSmartContentsHistory','_paths.removeRange(_index+1,_paths.length)','_serial>=128','256*1024*1024','_writing=true','file.writeAsBytes(png,flush:true)','controls=RasterControls()','history.changed?history.path:null','barrierDismissible:false','PopScope(canPop:false','controls.can(\'save\')','PhotoCraftToolRail(localControls:controls','ImageCanvasEditor(layerId:layer','autoCommit:true','onSave:store','LogicalKeyboardKey.keyS','LogicalKeyboardKey.keyT','history.undo()','history.redo()','コンテンツの変更を破棄しますか？'],
'Flutter/lib/photocraft_chrome.dart':['localControls??s?.raster?.controls',"localControls==null?'crop':null"],
'Flutter/lib/photocraft_smart_menu.dart':["['copy','edit','replace','export','to_layers']"],
'Flutter/lib/raster_docks.dart':["b.smartAction!(id,'edit',rev as int)",'サムネイルをダブルクリックしてコンテンツを編集'],
'Core/avs_core/src/photo_smart.rs':['edited_contents_replace_preserves_placement_and_old_bytes','assert_eq!(now,placement)','assert_eq!(e.revision,rev)','old.width==r.width&&old.height==r.height'],
'Flutter/test/photocraft408_test.dart':['undo and branch never overwrite','edit contents action only for embedded image'],
}
for p,terms in checks.items():
 s=(root/p).read_text();assert all(t in s for t in terms),(p,[t for t in terms if t not in s])
print('[PASS]',sum(map(len,checks.values())),'static wiring assertions')
# Independent actual PNG files: cancelled edit, accepted edit, copy isolation,
# branching without overwriting the original. Does not execute app history.
with tempfile.TemporaryDirectory() as td:
 d=Path(td);src=d/'parent.png';Image.new('RGBA',(9,7),(10,20,30,255)).save(src)
 sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();original=sha(src)
 work=d/'work';work.mkdir();stage=work/'source.png';shutil.copyfile(src,stage)
 a=work/'edit-1.png';b=work/'edit-2.png';c=work/'edit-3.png'
 for p,v in [(a,20),(b,50),(c,100)]:Image.new('RGBA',(9,7),(v,40,50,128)).save(p)
 assert sha(src)==sha(stage)==original
 branch=[stage,a,b];index=1;branch=branch[:index+1]+[c];assert branch[-1]==c and b.exists()
 accepted=d/'accepted.png';shutil.copyfile(branch[-1],accepted)
 assert sha(accepted)==sha(c)!=original and sha(src)==original
 with Image.open(accepted) as im:assert im.size==(9,7) and im.getpixel((0,0))==(100,40,50,128)
 shutil.rmtree(work);assert src.exists() and accepted.exists() and sha(src)==original
print('[PASS] independent PNG transaction / cancelled source / branch / accepted copy fixtures')
