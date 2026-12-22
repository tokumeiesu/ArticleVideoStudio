import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'environment_transfer_recovery.dart';

Future<Map<String,dynamic>> stageLocalGguf(XFile source,Directory root,void Function(String) report,void Function() check)=>stageLocalAiModel(source,root,report,check);

String localAiModelDisplayName(String name)=>name.split(RegExp(r'[/\\]')).last;

Future<Map<String,dynamic>> stageLocalAiModel(XFile source,Directory root,void Function(String) report,void Function() check,{String extension='gguf'})async{
  final modelName=localAiModelDisplayName(source.name);
  if(!const ['gguf','safetensors','bin'].contains(extension)||!modelName.toLowerCase().endsWith('.$extension'))throw FormatException('$extension を選択してください');
  final size=await source.length();if(size<(extension=='gguf'?24:extension=='bin'?48:16))throw const FormatException('モデルヘッダー不正');
  await root.create(recursive:true);final stage=await root.createTemp('.local-ai-');final part=File('${stage.path}/model.part');
  try{
    final out=await part.open(mode:FileMode.write);var count=0,last=-1;
    try{await for(final chunk in source.openRead()){check();count+=chunk.length;if(count>size)throw StateError('コピー元ファイルが変更されました');await out.writeFrom(chunk);final pct=(count/size*100).floor();if(last!=pct){last=pct;report('モデルコピー $pct%');}}await out.flush();}finally{await out.close();}
    check();if(count!=size)throw StateError('モデルコピー不完全');
    final input=await part.open();try{if(extension=='gguf'){if(ascii.decode(await input.read(4),allowInvalid:true)!='GGUF')throw const FormatException('GGUF形式不正');}else if(extension=='bin'){final bytes=await input.read(4);if(bytes.length!=4||ByteData.sublistView(bytes).getUint32(0,Endian.little)!=0x67676d6c)throw const FormatException('Whisper GGML形式不正');}else{final bytes=await input.read(9);if(bytes.length!=9||bytes[8]!=123)throw const FormatException('safetensors形式不正');final n=ByteData.sublistView(bytes).getUint64(0,Endian.little);if(n<2||n>100000000||n>size-8)throw const FormatException('safetensorsヘッダー不正');}}finally{await input.close();}
    report('モデル SHA-256検査');final sha=(await sha256.bind(part.openRead().map((bytes){check();return bytes;})).first).toString();check();
    final target=File('${root.path}/$sha.$extension');
    if(await FileSystemEntity.type(target.path,followLinks:false)==FileSystemEntityType.file&&await target.length()==size&&(await sha256.bind(target.openRead()).first).toString()==sha){check();}else{await publishVerifiedSetupFile(part,target,check:check,localStaged:true);}
    return {'source':'local','file':modelName,'size':size,'sha':sha};
  }finally{await stage.delete(recursive:true);}
}
