import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'graphics_inventory546.dart';

// Explicit CUDA selections are promoted to physical UUIDs after native verification.
// Other ordinals remain session-only and must never be persisted as identities.
bool validCudaUuid552(Object? value)=>value is String&&value.length==40&&RegExp(r'^GPU-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(value)&&value!='GPU-00000000-0000-0000-0000-000000000000';
String? savedWhisperCuda552(Map record){
  final id=record['cuda_uuid552'];if(id==null)return null;
  if(record['backend']!='cuda'||!validCudaUuid552(id))throw const FormatException('Whisper GPU設定不正');
  return id as String;
}
bool validGpuPreference553(String value)=>validCudaUuid552(value)||(value.startsWith('metal:')&&validMetalBootId549(value.substring(6)))||(value.startsWith('vulkan:')&&value.length==39&&validVulkanUuid548(value.substring(7)));
Future<String?> readGpuPreference553(File file)async{
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type==FileSystemEntityType.notFound)return null;
 if(type!=FileSystemEntityType.file||await file.length()>64)throw const FormatException('GPU設定不正');
 final value=await file.readAsString();if(value=='auto')return null;
 if(!validGpuPreference553(value))throw const FormatException('GPU設定不正');return value;
}
Future<void> writeGpuPreference553(File file,String? value)async{
 if(value!=null&&!validGpuPreference553(value))throw const FormatException('GPU設定不正');
 await file.parent.create(recursive:true);
 final type=await FileSystemEntity.type(file.path,followLinks:false);
 if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw const FormatException('GPU設定パス不正');
 final tmp=await file.parent.createTemp('.gpu553-');try{final f=File('${tmp.path}/selection');await f.writeAsString(value??'auto',flush:true);await f.rename(file.path);}finally{await tmp.delete(recursive:true);}
}
String? savedWhisperGpu553(Map record){
 final cuda=savedWhisperCuda552(record),metal=record['metal_boot553'];if(metal==null)return cuda;
 if(cuda!=null||record['backend']!='metal'||metal is! String||!validMetalBootId549(metal))throw const FormatException('Whisper Metal設定不正');
 return 'metal:$metal';
}
Future<String> readMetalReceipt553(Directory job)async{
 final file=File('${job.path}/metal-identity553.txt');
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=53)throw const FormatException('Metal GPU検査記録不正');
 final id=await file.readAsString();if(!validMetalBootId549(id))throw const FormatException('Metal GPU検査記録不正');return 'metal:$id';
}
Future<String> readVulkanReceipt553(Directory job)async{
 final file=File('${job.path}/vulkan-identity553.txt');
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=32)throw const FormatException('Vulkan GPU検査記録不正');
 final id=await file.readAsString();if(!validVulkanUuid548(id))throw const FormatException('Vulkan GPU検査記録不正');return 'vulkan:$id';
}
Future<int?> chooseGpuOrdinal547(BuildContext context,String backend,{int initial=-1,bool vulkanPhysical=false})async{
  var selected=initial;
  return showDialog<int>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setState)=>AlertDialog(
    title:Text(avsFormat822(context,'format.9aa499e69d38eabf',{'v1': (backend.toUpperCase()).toString()})),
    content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(backend=='cuda'?avsMessage822(context,'gui.d71e236f6bda00c6'):backend=='metal'?avsMessage822(context,'gui.3ea77b683798798c'):backend=='vulkan'&&vulkanPhysical?avsMessage822(context,'gui.5f40a21cda36fa55'):avsMessage822(context,'gui.9151bcff51d921ac')),
      DropdownButton<int>(isExpanded:true,value:selected,items:[ DropdownMenuItem(value:-1,child:Text(avsMessage822(context,'gui.deebb2548e6dc1ad'))),for(var i=0;i<64;i++)DropdownMenuItem(value:i,child:Text('GPU $i'))],onChanged:(v){if(v!=null)setState(()=>selected=v);}),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,selected),child: Text(avsMessage822(context,'gui.15e2bf814a644365')))],
  )));
}
