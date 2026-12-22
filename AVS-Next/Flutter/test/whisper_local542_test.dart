import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/local_gguf322.dart';
import '../lib/bundled_whisper.dart';

void main(){
 late Directory root;
 late Directory source;
 setUp(()async{root=await Directory.systemTemp.createTemp('avs-whisper542-');source=await root.createTemp('source-');});
 tearDown(()async{await root.delete(recursive:true);});
 Future<XFile> model(List<int> bytes)async{final f=File('${source.path}/ggml-local.bin');await f.writeAsBytes(bytes);return XFile(f.path);}
 final raw=[0x6c,0x6d,0x67,0x67,...List<int>.filled(80,0)];
 test('display name drops mixed platform path separators',(){
  expect(localAiModelDisplayName(r'C:\fixture/source\my model.bin'),'my model.bin');
  expect(localAiModelDisplayName('/fixture/model.bin'),'model.bin');
 });
 test('local GGML copies once and records actual size and digest',()async{
  final models=Directory('${root.path}/models');final picked=await model(raw);
  final spec=await stageLocalAiModel(picked,models,(_){},(){},extension:'bin');
  expect(spec,{'source':'local','file':'ggml-local.bin','size':raw.length,'sha':sha256.convert(raw).toString()});
  expect(whisperLocalSpec542(spec),spec);
  expect(await File('${models.path}/${spec['sha']}.bin').readAsBytes(),raw);
  expect(await stageLocalAiModel(picked,models,(_){},(){},extension:'bin'),spec);
  expect((await models.list().toList()).length,1);
 });
 test('invalid magic leaves old files and selection unchanged',()async{
  final models=await Directory('${root.path}/models').create();final selection=File('${models.path}/model-selection.json');await selection.writeAsString('old');
  final picked=await model([0x47,0x47,0x55,0x46,...List<int>.filled(80,0)]);
  await expectLater(stageLocalAiModel(picked,models,(_){},(){},extension:'bin'),throwsFormatException);
  expect(await selection.readAsString(),'old');expect((await models.list().toList()).length,1);
 });
 test('cancelled copy leaves no staged file',()async{
  final models=Directory('${root.path}/models');final picked=await model(raw);
  await expectLater(stageLocalAiModel(picked,models,(_){},(){throw StateError('cancel');},extension:'bin'),throwsStateError);
  expect(await models.list().toList(),isEmpty);
 });
 test('descriptor has no provider path or artificial upper size limit',(){
  final spec={'source':'local','file':'large.bin','size':150*1024*1024*1024,'sha':List.filled(64,'a').join()};
  expect(whisperLocalSpec542(spec),spec);
  expect(()=>whisperLocalSpec542({...spec,'path':'/tmp/other.bin'}),throwsFormatException);
  expect(()=>whisperLocalSpec542({...spec,'sha':'../wrong'}),throwsFormatException);
 });
}
