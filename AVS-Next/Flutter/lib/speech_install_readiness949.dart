import 'dart:convert';
import 'dart:io';

/// Only checks candidate installation files. Execution still validates the
/// full provider inventory and probes synthesis through the existing worker.
Future<bool> nonemptyRegularSpeechFile949(String path)async{
 return await FileSystemEntity.type(path,followLinks:false)==FileSystemEntityType.file&&await File(path).length()>0;
}
Future<Map?> readSpeechReceipt949(String path,{int limit=16*1024*1024})async{
 if(!await nonemptyRegularSpeechFile949(path)||await File(path).length()>limit)return null;
 final value=jsonDecode(await File(path).readAsString());return value is Map?value:null;
}
bool relativeSpeechPath949(String name)=>!name.contains(chr92speech949)&&!name.contains(':')&&
  name.split('/').every((p)=>p.isNotEmpty&&p!='.'&&p!='..');
const chr92speech949='\\';

Future<bool> desktopSpeechPythonPresent949(Directory root)async{
 final path='${root.path}/python-path.json';
 if(!await nonemptyRegularSpeechFile949(path)||await File(path).length()>4096)return false;
 final value=jsonDecode(await File(path).readAsString());
 return value is String&&value.isNotEmpty&&File(value).absolute.path==value&&
   await FileSystemEntity.type(value)==FileSystemEntityType.file&&await File(value).length()>0;
}
Future<bool> desktopVoicevoxFiles949(Directory root)async{
 try{
   if(!await desktopSpeechPythonPresent949(root))return false;
   final base='${root.path}/0.16.4',voice='$base/voicevox';
   if(await readSpeechReceipt949('$base/.avs-receipt.json')==null)return false;
   final m=await readSpeechReceipt949('$voice/manifest.json'),onnx=m?['onnxruntime'],dict=m?['dictionary'];
   if(onnx is! String||dict is! String||!relativeSpeechPath949(onnx)||!relativeSpeechPath949(dict))return false;
   return await nonemptyRegularSpeechFile949('$voice/$onnx')&&
     await nonemptyRegularSpeechFile949('$voice/$dict/sys.dic')&&
     await nonemptyRegularSpeechFile949('$voice/0.vvm');
 }catch(_){return false;}
}
Future<bool> desktopAivisFiles949(Directory root,String rid)async{
 try{
  if(!await desktopSpeechPythonPresent949(root))return false;
  final base='${root.path}/1.2.0',m=await readSpeechReceipt949('$base/.avs-receipt.json');
  final entry=m?['entry'],files=m?['files'];
  if(entry is! String||!relativeSpeechPath949(entry)||files is! Map||!files.containsKey(entry)||
    entry.split('/').last!=(rid=='win-x64'?'run.exe':'run'))return false;
  return await nonemptyRegularSpeechFile949('$base/$entry');
 }catch(_){return false;}
}
