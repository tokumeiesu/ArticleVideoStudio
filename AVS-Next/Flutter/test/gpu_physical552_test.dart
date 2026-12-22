import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/gpu_device547.dart';
import 'package:avs_next/graphics_inventory546.dart';
void main(){
 const id='GPU-00000000-0000-0000-0000-000000000001';
 test('only full nonzero UUID may be restored',(){
   expect(validCudaUuid552(id),isTrue);
   for(final v in [null,0,'0','physical:1','cuda1','GPU-00000000-0000-0000-0000-000000000000','$id\n']){expect(validCudaUuid552(v),isFalse);}
 });
 test('Whisper old settings compatible and physical selection is CUDA only',(){
   expect(savedWhisperCuda552({'backend':'cuda','name':'base'}),isNull);
   expect(savedWhisperCuda552({'backend':'cuda','cuda_uuid552':id}),id);
   for(final v in ['physical:1','1',0,'GPU-00000000-0000-0000-0000-000000000000']){expect(()=>savedWhisperCuda552({'backend':'cuda','cuda_uuid552':v}),throwsFormatException);}
   expect(()=>savedWhisperCuda552({'backend':'vulkan','cuda_uuid552':id}),throwsFormatException);
 });
 test('normal LLM physical preference survives reload and resets explicitly',()async{
   final root=await Directory.systemTemp.createTemp('avs552-');try{
     final f=File('${root.path}/normal-cuda552.txt');expect(await readCudaPreference546(f),isNull);
     await writeCudaPreference546(f,id);expect(await readCudaPreference546(File(f.path)),id);
     await writeCudaPreference546(f,null);expect(await readCudaPreference546(f),isNull);
   }finally{await root.delete(recursive:true);}
 });
}
