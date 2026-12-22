import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/graphics_inventory546.dart';
void main(){
 final first={'name':'Vulkan0','kind':'gpu','free':123,'total':456};
 final second={'name':'Vulkan1','kind':'shared','free':null,'total':null};
 test('backend reported memory and unknown memory',(){final rows=parseGraphicsInventory546(jsonEncode([first,second]),'vulkan');expect(rows[0].free,123);expect(rows[1].total,isNull);expect(rows[1].memoryLabel,'メモリ情報不明');});
 test('reject mismatched devices, duplicates and impossible values',(){for(final data in [[first,{...second,'name':'vulkan0'}],[{...first,'free':999}],[{...first,'total':null}],[{...first,'name':'Metal0'}]]){expect(()=>parseGraphicsInventory546(jsonEncode(data),'vulkan'),throwsFormatException);}});
 test('CUDA UUID persists and reset is explicit',()async{final root=await Directory.systemTemp.createTemp();try{final file=File('${root.path}/selection');const id='GPU-00000000-0000-0000-0000-000000000001';expect(await readCudaPreference546(file),isNull);await writeCudaPreference546(file,id);expect(await readCudaPreference546(file),id);await writeCudaPreference546(file,null);expect(await readCudaPreference546(file),isNull);await file.writeAsString('cuda1');await expectLater(readCudaPreference546(file),throwsFormatException);}finally{await root.delete(recursive:true);}});
 test('Vulkan identity is optional, unique and backend-specific',(){
  const id='00000000000000000000000000000001';
  final rows=parseGraphicsInventory546(jsonEncode([first,{...second,'uuid':id}]),'vulkan');expect(rows[0].uuid,isNull);expect(rows[1].uuid,id);
  expect(()=>parseGraphicsInventory546(jsonEncode([{...first,'uuid':id},{...second,'uuid':id}]),'vulkan'),throwsFormatException);
  expect(()=>parseGraphicsInventory546(jsonEncode([{...first,'name':'Metal0','uuid':id}]),'metal'),throwsFormatException);
  expect(()=>parseGraphicsInventory546(jsonEncode([{...first,'uuid':'00000000000000000000000000000000'}]),'vulkan'),throwsFormatException);
 });
 test('saved Vulkan identity is not an ordinal and can be reset',()async{
  final root=await Directory.systemTemp.createTemp();try{final file=File('${root.path}/selection');const id='00000000000000000000000000000002';
   expect(await readVulkanPreference548(file),isNull);await writeVulkanPreference548(file,id);expect(await readVulkanPreference548(file),id);await writeVulkanPreference548(file,null);expect(await readVulkanPreference548(file),isNull);await file.writeAsString('Vulkan1');await expectLater(readVulkanPreference548(file),throwsFormatException);
  }finally{await root.delete(recursive:true);}
 });
 test('Metal boot identity is single-device and backend-specific',(){
  const id='12345678-1234-1234-1234-123456789abc:0000000000000001';
  final metal={...first,'name':'Metal0','metal_boot_id':id};
  expect(parseGraphicsInventory546(jsonEncode([metal]),'metal').single.metalBootId,id);
  expect(()=>parseGraphicsInventory546(jsonEncode([metal,{...second,'name':'Metal1'}]),'metal'),throwsFormatException);
  expect(()=>parseGraphicsInventory546(jsonEncode([{...first,'metal_boot_id':id}]),'vulkan'),throwsFormatException);
  expect(()=>parseGraphicsInventory546(jsonEncode([{...metal,'metal_boot_id':'Metal0'}]),'metal'),throwsFormatException);
 });
 test('Metal boot-scoped selection persists and reset is explicit',()async{
  final root=await Directory.systemTemp.createTemp();try{
   final file=File('${root.path}/selection');const id='12345678-1234-1234-1234-123456789abc:0000000000000001';
   expect(await readMetalPreference549(file),isNull);await writeMetalPreference549(file,id);expect(await readMetalPreference549(file),id);
   await writeMetalPreference549(file,null);expect(await readMetalPreference549(file),isNull);
   await file.writeAsString('Metal0');await expectLater(readMetalPreference549(file),throwsFormatException);
  }finally{await root.delete(recursive:true);}
 });
}
