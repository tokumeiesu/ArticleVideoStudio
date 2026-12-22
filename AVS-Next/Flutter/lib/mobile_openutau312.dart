// Next ABI311 consumer. Only app-bundled native code; no runtime library download.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'bundled_voice.dart';
import 'bundled_teto_preparation.dart';
import 'environment_tasks.dart';
import 'inference_memory.dart';
import 'platform/native_library.dart' as platform;
import 'voice_score295.dart';
import 'vocal_openutau587.dart';

const mobileOpenUtauEnvironment='openutau.mobile.worldline';
const _cap=256*1024;
typedef _CallNative=Int32 Function(Pointer<Uint8>,Int32,Pointer<Uint8>,Int32,Pointer<Uint8>,Int32);
typedef _CallDart=int Function(Pointer<Uint8>,int,Pointer<Uint8>,int,Pointer<Uint8>,int);
DynamicLibrary _checked(){final l=platform.openBundledOpenUtau();if(l.lookupFunction<Int32 Function(),int Function()>('avs_openutau311_abi')()!=311)throw StateError('OpenUtau ABI不一致');l.lookupFunction<_CallNative,_CallDart>('avs_openutau311_call');l.lookupFunction<Void Function(),void Function()>('avs_openutau311_cancel');return l;}
final bool _available=(){try{_checked();return true;}catch(_){return false;}}();
bool get mobileOpenUtauAvailable=>_available&&mobileTetoPreparationAvailable;
Map<String,dynamic> _call(String request){
 final bytes=utf8.encode(request);if(bytes.isEmpty||bytes.length>_cap)throw const FormatException('OpenUtau要求容量');
 final call=_checked().lookupFunction<_CallNative,_CallDart>('avs_openutau311_call');
 final input=calloc<Uint8>(bytes.length),output=calloc<Uint8>(_cap),error=calloc<Uint8>(8192);
 try{input.asTypedList(bytes.length).setAll(0,bytes);final count=call(input,bytes.length,output,_cap,error,8192);
  if(count<1||count>_cap){final raw=error.asTypedList(8192);final end=raw.indexOf(0);throw StateError('OpenUtau $count: ${utf8.decode(raw.sublist(0,end<0?8192:end),allowMalformed:true)}');}
  final value=jsonDecode(utf8.decode(output.asTypedList(count)));if(value is! Map<String,dynamic>)throw const FormatException('OpenUtau応答形式');return value;
 }finally{calloc.free(input);calloc.free(output);calloc.free(error);}
}
Future<Map<String,dynamic>> callMobileOpenUtau598(String raw)=>Isolate.run(()=>_call(raw));
Future<Directory> mobileOpenUtauRoot()async{final d=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/openutau/core312');await d.create(recursive:true);if(await FileSystemEntity.type(d.path,followLinks:false)!=FileSystemEntityType.directory)throw StateError('OpenUtau保存先不正');return Directory(await d.resolveSymbolicLinks());}
// Foundation fixed 120 BPM plan; explicit rests. Existing VoiceScore conversion
// preserves the shared DAW tempo map and rejects polyphony. Classic WORLDLINE
// admits a 10-tick ornament; the 39-tick floor remains for speech providers.
List<Map<String,dynamic>> mobileOpenUtauPlan(VoiceScore score)=>mobileOpenUtauPlan807(score);
// Same whitelist as the managed job. Registry entries are display data only.
List<String> _phonemizers(Map<String,dynamic> registry){
 const names={'JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapanesePresampPhonemizer','JapaneseCVPhonemizer','DefaultPhonemizer'};
 return (registry['phonemizers'] as List).map((x)=>(x as Map)['id'] as String).where((x)=>(x.startsWith('OpenUtau.Plugin.Builtin.')||x=='OpenUtau.Core.DefaultPhonemizer'||x=='OpenUtau.Core.Phonemizer.DefaultPhonemizer')&&names.contains(x.split('.').last)).toSet().toList();
}
// Validate a real PCM16 stereo WAV, including nonzero audio; no fallback tone.
void verifyMobileOpenUtauWave(Uint8List bytes)=>verifyOpenUtauSignal759(bytes);

class MobileOpenUtauSession {
 static bool _busy=false;
 final _cancel=BundledVoiceCancel();bool _nativeActive=false;
 void check()=>_cancel.check();
 void cancel(){_cancel.stop();if(_nativeActive){try{_checked().lookupFunction<Void Function(),void Function()>('avs_openutau311_cancel')();}catch(_){}}}
 Future<T> run<T>(Future<T> Function(Directory,Map<String,dynamic>,String) work,void Function(String) report)async{
  if(!mobileOpenUtauAvailable||_busy)throw StateError('OpenUtau同梱ホスト未接続または処理中');_busy=true;
  try{return await inferenceMemory.run(MemoryNeed('モバイルOpenUtau WORLDLINE',2*memoryGiB),()async{
   final root=await mobileOpenUtauRoot();report('公式音源をCore用に再照合・配置');final digest=await stageMobileTetoForHost(root,_cancel);check();
   report('WORLDLINE実合成自己診断');final probe=await request({'op':'probe','root':root.path});if(probe['ok']!=true)throw StateError('WORLDLINE検査失敗');
   final registry=await request({'op':'list','root':root.path});final singers=(registry['singers'] as List).cast<Map>();final phonemizers=_phonemizers(registry);
   if(singers.isEmpty||phonemizers.isEmpty)throw StateError('正式歌手・Phonemizerがありません');
   return await work(root,{'singers':singers,'phonemizers':phonemizers},digest);
  },check:check);}finally{_busy=false;}
 }
 Future<Map<String,dynamic>> request(Map<String,dynamic> value)async{check();final raw=jsonEncode(value);_nativeActive=true;try{final result=await callMobileOpenUtau598(raw);check();return result;}finally{_nativeActive=false;}}
 Future<Uint8List> render(Directory root,List<Map<String,dynamic>> plan,String singer,String phonemizer)async{
  final exports=Directory('${root.path}/Exports');await exports.create(recursive:true);if(await FileSystemEntity.type(exports.path,followLinks:false)!=FileSystemEntityType.directory)throw StateError('歌唱保存先不正');final job=await root.createTemp('avs-output-');final name=job.uri.pathSegments.where((p)=>p.isNotEmpty).last;final file=File('${exports.path}/$name.wav');
  if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.notFound){await job.delete(recursive:true);throw StateError('歌唱保存先の衝突');}
  try{final reply=await request({'op':'render','root':root.path,'plan':plan,'singer':singer,'phonemizer':phonemizer,'output':file.path});if(reply['ok']!=true||await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()>openUtauMaxWave759)throw StateError('正式歌唱出力なし');final bytes=await file.readAsBytes();verifyMobileOpenUtauWave(bytes);check();return bytes;}finally{try{if(await FileSystemEntity.type(file.path,followLinks:false)==FileSystemEntityType.file)await file.delete();}finally{await job.delete(recursive:true);}}
 }
}
Future<bool> setupMobileOpenUtau(BuildContext context)async{
 if(!mobileOpenUtauAvailable)return false;
 if(!await setupMobileTetoBank(context,forHost:true)||!context.mounted)return false;
 try{return await environmentTasks.run<bool>(mobileOpenUtauEnvironment,(report)async{
  final session=MobileOpenUtauSession();environmentTasks.setCancellation(mobileOpenUtauEnvironment,session.cancel);
  try{return await session.run((root,registry,digest)async{
   final singers=(registry['singers'] as List).cast<Map>();final phon=(registry['phonemizers'] as List).cast<String>();
   // Test the admitted official bank, not merely the synthetic probe. Try the
   // available Japanese built-in phonemizers; only an actual valid waveform passes.
   final ordered=[for(final name in ['JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapaneseCVPhonemizer','JapanesePresampPhonemizer','DefaultPhonemizer']) ...phon.where((p)=>p.endsWith('.$name'))];
   Object? last;for(final singer in singers){for(final p in ordered){session.check();report('公式音源実合成検査: ${singer['name']}');try{final wav=await session.render(root,[{'Length':960,'Pitch':60,'Lyric':'あ','Intensity':100}],singer['id'] as String,p);session.check();report('実歌唱PCM検査成功 ${sha256.convert(wav).toString().substring(0,12)}');return true;}catch(e){session.check();last=e;}}}throw StateError('公式歌唱検査失敗: $last');
  },report);}finally{environmentTasks.setCancellation(mobileOpenUtauEnvironment,null);}
 },readyMessage:'公式音源・正式WORLDLINE歌唱PCM検査成功')==true;}catch(_){return false;}
}
