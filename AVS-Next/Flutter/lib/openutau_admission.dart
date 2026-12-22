import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'inference_memory.dart';

// Foundation StudioOpenUtauAdmissionR141c1: admission estimate only.
// The legacy worker still checks all sealed bundle files before launching.
int estimateOpenUtauMemory(List<int> bytes,String expected,{required bool render}){
 if(bytes.isEmpty||bytes.length>16*memoryMiB||!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(expected)||sha256.convert(bytes).toString()!=expected.toLowerCase())throw const FormatException('OpenUtau manifest SHA-256不一致');
 final value=jsonDecode(utf8.decode(bytes));
 if(value is! Map||value['schema']!=1||value['engine']!='OpenUtau 0.1.565'||value['files'] is! Map)throw const FormatException('OpenUtau manifest形式不一致');
 final files=value['files'] as Map;final names=<String>{};var total=0,banks=0;
 if(files.isEmpty||files.length>20000)throw const FormatException('OpenUtau manifest件数上限');
 for(final row in files.entries){
  final name=row.key,size=row.value is Map?(row.value as Map)['bytes']:null;
  if(name is! String||!names.add(name.toLowerCase())||(!name.startsWith('host/')&&!name.startsWith('voicebanks/'))||size is! int||size<0||size>8*memoryGiB-total)throw const FormatException('OpenUtau manifest項目・容量不正');
  total+=size;if(name.startsWith('voicebanks/'))banks+=size;
 }
 return 2*banks+(render?3072:1024)*memoryMiB;
}
Future<T> runOpenUtauAdmission<T>(String bundle,String expected,{required bool render,required Future<T> Function() run})async{
 final file=File('$bundle/manifest.json');
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()>16*memoryMiB)throw const FormatException('OpenUtau manifest不正');
 final need=estimateOpenUtauMemory(await file.readAsBytes(),expected,render:render);
 return inferenceMemory.run(MemoryNeed(render?'OpenUtau 歌声合成':'OpenUtau 音源診断',need),run);
}

/// Installation evidence only: no process launch, sample generation or
/// permission change. Full manifest file hashing remains in the worker.
Future<({String path,String sha})?> officialTetoBundle948(Directory root,String rid)async{
  Future<Map?> record(String name)async{
    final path='${root.path}/$name';
    if(await FileSystemEntity.type(path,followLinks:false)!=FileSystemEntityType.file)return null;
    final f=File(path);if(await f.length()>65536)return null;
    final row=jsonDecode(await f.readAsString());return row is Map?row:null;
  }
  try{
    final main=await record('receipt.json'),voice=await record('teto-receipt.json');
    if(main==null||voice==null||main['rid']!=rid||
       voice['source']!='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip'||
       voice['license']!='https://kasaneteto.jp/guideline/voice.html')return null;
    final base=main['manifestSha256'],sha=voice['manifestSha256'];
    final hex=RegExp(r'^[a-f0-9]{64}$');
    if(base is! String||sha is! String||!hex.hasMatch(base)||!hex.hasMatch(sha)||voice['baseManifestSha256']!=base)return null;
    final bundle='${root.path}/openutau-voices/$sha/bundle',manifest=File('$bundle/manifest.json');
    if(await FileSystemEntity.type(manifest.path,followLinks:false)!=FileSystemEntityType.file||
       await manifest.length()>16*memoryMiB)return null;
    final raw=await manifest.readAsBytes();
    estimateOpenUtauMemory(raw,sha,render:false);
    final files=(jsonDecode(utf8.decode(raw)) as Map)['files'] as Map;
    final host=rid.startsWith('win-')?'host/AvsOpenUtauHost.exe':'host/AvsOpenUtauHost';
    final bankPaths=files.keys.whereType<String>().where((n)=>n.startsWith('voicebanks/'));
    bool safe(String name)=>!name.contains('\\')&&!name.contains(':')&&name.split('/').every((p)=>p.isNotEmpty&&p!='.'&&p!='..');
    Future<bool> exists(String name)async{
      if(!safe(name)||files[name] is! Map)return false;
      final path='$bundle/$name',f=File(path),size=files[name]['bytes'];
      return size is int&&size>0&&await FileSystemEntity.type(path,followLinks:false)==FileSystemEntityType.file&&await f.length()==size;
    }
    if(!await exists(host))return null;
    var wav=false,oto=false,character=false;
    for(final name in bankPaths){
      final lower=name.toLowerCase();
      if(!wav&&lower.endsWith('.wav'))wav=await exists(name);
      if(!oto&&lower.endsWith('/oto.ini'))oto=await exists(name);
      if(!character&&RegExp(r'/character\.(txt|yaml|yml)$').hasMatch(lower))character=await exists(name);
      if(wav&&oto&&character)return(path:bundle,sha:sha);
    }
  }on FileSystemException{return null;}on FormatException{return null;}
  return null;
}
