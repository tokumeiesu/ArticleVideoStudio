import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/comfy_outputs510.dart';

void main(){
 test('SD model trial uses official loader, sampler, decode and SaveImage',(){
  final workflow=ComfyModelTrial528.workflow('fixture.safetensors','AVS528_test');
  expect(workflow.length,7);expect(workflow['1']['inputs']['ckpt_name'],'fixture.safetensors');
  expect(workflow['5']['inputs']['model'],['1',0]);expect(workflow['6']['inputs']['samples'],['5',0]);
  expect(workflow['7']['inputs']['images'],['6',0]);expect(workflow['7']['inputs']['filename_prefix'],'AVS528_test');
 });
 test('official output catalog rejects unsafe paths, invalid size and duplicate rows',(){
  final row={'path':'生成/画像.png','size':10};
  final value={'schema':1,'running':1,'pending':2,'outputs':[row],'limited':false};
  final parsed=ComfyOutputCatalog510.parse(value);
  expect(parsed.rows.single.path,'生成/画像.png');expect(parsed.pending,2);
  for(final path in ['../x.png','/x.png','a\\x.png','a//x.png','a/x.safetensors','C:/x.png']){
   expect(()=>ComfyOutput510.parse({'path':path,'size':10}),throwsFormatException);
  }
  expect(()=>ComfyOutput510.parse({'path':'a.png','size':0}),throwsFormatException);
  expect(()=>ComfyOutputCatalog510.parse({...value,'outputs':[row,row]}),throwsFormatException);
 });
 test('real file validation rejects changed file, missing file and symlink',()async{
  final tmp=await Directory.systemTemp.createTemp('avs-output510-');
  try{
   final root=Directory('${await tmp.resolveSymbolicLinks()}/output');await root.create();
   final file=File('${root.path}/image.png');await file.writeAsBytes([1,2,3]);
   final row=ComfyOutput510.parse({'path':'image.png','size':3});
   expect((await row.checkedFile(root)).path,await file.resolveSymbolicLinks());
   await file.writeAsBytes([1,2]);await expectLater(row.checkedFile(root),throwsStateError);
   await file.delete();await expectLater(row.checkedFile(root),throwsStateError);
   if(!Platform.isWindows){final outside=File('${tmp.path}/outside.png');await outside.writeAsBytes([1,2,3]);await Link(file.path).create(outside.path);await expectLater(row.checkedFile(root),throwsStateError);}
  }finally{await tmp.delete(recursive:true);}
 });
}
