import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/gpu_device547.dart';
void main(){
 const cuda='GPU-00000000-0000-0000-0000-000000000001';
 const vk='vulkan:00000000000000000000000000000002';
 const metal='metal:00000000-0000-0000-0000-000000000001:0000000000000002';
 test('tagged preferences validate without saving ordinal selectors',(){
   for(final v in [cuda,vk,metal]){expect(validGpuPreference553(v),isTrue);}
   for(final v in ['vulkan:select:0','metal:select','vulkan:00000000000000000000000000000000','metal:00000000-0000-0000-0000-000000000001:0000000000000000','0','$vk\n']){expect(validGpuPreference553(v),isFalse);}
 });
 test('one atomic preference replaces the prior backend and reset is explicit',()async{
   final dir=await Directory.systemTemp.createTemp('avs553-');try{
     final file=File('${dir.path}/normal-cuda552.txt');expect(await readGpuPreference553(file),isNull);
     await file.writeAsString(cuda);expect(await readGpuPreference553(file),cuda);
     for(final v in [vk,metal,cuda]){await writeGpuPreference553(file,v);expect(await readGpuPreference553(File(file.path)),v);}
     await writeGpuPreference553(file,null);expect(await readGpuPreference553(file),isNull);
     await file.writeAsString('metal:select');await expectLater(readGpuPreference553(file),throwsFormatException);
   }finally{await dir.delete(recursive:true);}
 });
 test('Whisper preserves old CUDA and refuses conflicting Metal identities',(){
   expect(savedWhisperGpu553({'backend':'cuda','cuda_uuid552':cuda}),cuda);
   expect(savedWhisperGpu553({'backend':'metal','metal_boot553':metal.substring(6)}),metal);
   expect(savedWhisperGpu553({'backend':'vulkan'}),isNull);
   expect(()=>savedWhisperGpu553({'backend':'vulkan','metal_boot553':metal.substring(6)}),throwsFormatException);
   expect(()=>savedWhisperGpu553({'backend':'cuda','cuda_uuid552':cuda,'metal_boot553':metal.substring(6)}),throwsFormatException);
 });
}
