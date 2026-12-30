import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_model_library559.dart';
import 'package:avs_next/comfy_media559.dart';
import 'package:avs_next/comfy_workspace557.dart';
// Darwin's system temp path can contain the /var symlink. Production
// deliberately rejects symlink ancestors; use the same physical temp root.
Future<Directory> physicalTemp() async {
 final logical = await Directory.systemTemp.createTemp('model559-');
 return Directory(await logical.resolveSymbolicLinks());
}
void main(){
 test('video graph routes to real native video recipe',(){
  final plan=videoGraph559(videoTemplate559);expect(plan.$1,'2');expect(plan.$2['frames'],5);expect(plan.$3,'AVS Video');expect(comfyRunRoute557(videoTemplate559),ComfyRunRoute557.video559);
  final bad=jsonDecode(videoTemplate559) as Map;bad['2']['inputs']['video']=['1',1];expect(()=>videoGraph559(jsonEncode(bad)),throwsFormatException);
  bad['2']['inputs']['video']=['1',0];bad['1']['inputs']['fps']=31;expect(()=>videoGraph559(jsonEncode(bad)),throwsFormatException);
 });
 test('model path rejection and category coverage',(){
  expect(modelCategories559.length,28);for(final s in ['..','CON.bin','a/b','a\\b','file.','a:foo','.part']){expect(modelSegment559(s),false,reason:s);}expect(modelName559('model.gguf'),true);expect(modelName559('run.py'),false);
 });
 for(final mobile in [true,false])test('real local model import, checksum, conflict, move, park and restore ($mobile)',()async{
  final dir=await physicalTemp();addTearDown(()=>dir.delete(recursive:true));final store=ModelStore559(Directory('${dir.path}/ai-runtime'),mobile:mobile);
  final f=File('${dir.path}/source.safetensors');await f.writeAsString('fixture');
  await store.importFile(XFile(f.path),'checkpoints','nested/model.safetensors',(){},(_){});
  var row=(await store.inventory()).rows.single;expect(row.relative,'checkpoints/nested/model.safetensors');expect(row.size,7);expect((await store.digest(row)).length,64);
  await expectLater(store.importFile(XFile(f.path),'checkpoints','nested/model.safetensors',(){},(_){}),throwsStateError);
  await store.relocate(row,'loras','model.safetensors',(){});row=(await store.inventory()).rows.single;expect(row.relative,'loras/model.safetensors');
  await store.park(row,(){});row=(await store.inventory()).rows.single;expect(row.parked,true);
  await store.restore(row,(){});row=(await store.inventory()).rows.single;expect(row.relative,'loras/model.safetensors');expect(await row.file.readAsString(),'fixture');expect(await f.readAsString(),'fixture');
 });
 test('cancelled import never publishes a partial file',()async{
  final dir=await physicalTemp();addTearDown(()=>dir.delete(recursive:true));final s=ModelStore559(Directory('${dir.path}/ai-runtime'),mobile:true);final f=File('${dir.path}/model.bin');await f.writeAsBytes([1,2,3]);
  await expectLater(s.importFile(XFile(f.path),'checkpoints','model.bin',()=>throw StateError('cancel'),(_){}),throwsStateError);expect((await s.inventory()).rows,isEmpty);
 });
}
