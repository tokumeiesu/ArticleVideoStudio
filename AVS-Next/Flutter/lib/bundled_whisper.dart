import 'avs_language822.dart';
import 'package:file_selector/file_selector.dart';
import 'local_gguf322.dart';
import 'environment_transfer_recovery.dart';
import 'inference_memory.dart';
// Fixed model identities and download contract ported from Avalonia R104 and
// Next whisper_job.py. Executable code is supplied by the signed application.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'platform/native_library.dart' as platform;
import 'environment_tasks.dart';

const _revision='80da2d8bfee42b0e836fc3a9890373e5defc00a6';
const _models=<String,(int,String)>{
  'tiny':(77691713,'be07e048e1e599ad46341c8d2a135645097a538221678b7acdd1b1919c6e1b21'),
  'base':(147951465,'60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe'),
};
const _hosts={'huggingface.co','cdn-lfs-us-1.hf.co','cdn-lfs-eu-1.hf.co','us.aws.cdn.hf.co','us.gcp.cdn.hf.co','cas-bridge.xethub.hf.co','cas-bridge.xethub-eu.hf.co'};
int _abi()=>platform.openBundledWhisper().lookupFunction<Int32 Function(),int Function()>('avs_whisper_job272_abi')();
bool get bundledWhisperAvailable {try{return _abi()==272;}catch(_){return false;}}
String get bundledWhisperGpuName=>platform.bundledWhisperGpu530Name;
bool get bundledWhisperGpuAvailable {try{return platform.openBundledWhisperGpu530().lookupFunction<Int32 Function(),int Function()>('avs_whisper_gpu530_abi')()==530;}catch(_){return false;}}
bool _busy=false;
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/whisper/bundled272');
File _model(Directory root,String name)=>File('${root.path}/${_models[name]!.$2}.bin');
Future<bool> _valid(File file,String name,{void Function()? check})async{
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file)return false;
 final spec=_models[name]!;return await file.length()==spec.$1&&(await sha256.bind(file.openRead().map((bytes){check?.call();return bytes;})).first).toString()==spec.$2;
}
// Keep legacy tiny/base records readable. Local records contain only a data
// identity, never a provider path or an executable; both consumers use the
// same content-addressed file inside the app's private model directory.
Map<String,dynamic> whisperLocalSpec542(Object? value){
 if(value is! Map||value.length!=4||value['source']!='local'||value['file'] is! String||!(value['file'] as String).toLowerCase().endsWith('.bin')||value['size'] is! int||(value['size'] as int)<48||value['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(value['sha'] as String))throw const FormatException('Whisper GGML記録不正');
 return Map<String,dynamic>.from(value);
}
Future<Map<String,dynamic>?> _selected(Directory root)async{
 final record=File('${root.path}/model-selection.json');if(await FileSystemEntity.type(record.path,followLinks:false)!=FileSystemEntityType.file||await record.length()>16384)return null;
 final value=jsonDecode(await record.readAsString());if(value is! Map||value['abi']!=272)return null;
 if(value['name']=='local'){whisperLocalSpec542(value['model']);}else if(!_models.containsKey(value['name']))return null;
 return Map<String,dynamic>.from(value);
}
File _selectionModel(Directory root,Map<String,dynamic> selection)=>selection['name']=='local'?File('${root.path}/${whisperLocalSpec542(selection['model'])['sha']}.bin'):_model(root,selection['name'] as String);
Future<bool> _validSelection(File model,Map<String,dynamic> selection,{void Function()? check})async{
 if(selection['name']!='local')return _valid(model,selection['name'] as String,check:check);
 final spec=whisperLocalSpec542(selection['model']);
 if(await FileSystemEntity.type(model.path,followLinks:false)!=FileSystemEntityType.file||await model.length()!=spec['size'])return false;
 final f=await model.open();try{final bytes=await f.read(4);if(bytes.length!=4||ByteData.sublistView(bytes).getUint32(0,Endian.little)!=0x67676d6c)return false;}finally{await f.close();}
 return (await sha256.bind(model.openRead().map((bytes){check?.call();return bytes;})).first).toString()==spec['sha'];
}
Future<bool> _gpuSelected(Directory root)async{
 final record=File('${root.path}/model-selection.json');if(await FileSystemEntity.type(record.path,followLinks:false)==FileSystemEntityType.notFound)return false;
 if(await FileSystemEntity.type(record.path,followLinks:false)!=FileSystemEntityType.file||await record.length()>16384)throw const FormatException('Whisper設定不正');
 final data=jsonDecode(await record.readAsString());if(data is! Map||data['abi']!=272)throw StateError('Whisper設定不正');
 final backend=data['backend']??'cpu';if(backend=='cpu')return false;
 if(backend!=bundledWhisperGpuName||!bundledWhisperGpuAvailable)throw StateError('保存されたWhisper GPUが利用できません。CPUに自動変更しません');return true;
}
Future<bool> bundledWhisperModelPresent()async{
 try{final root=await _root(),selection=await _selected(root);await _gpuSelected(root);return selection!=null&&await _validSelection(_selectionModel(root,selection),selection);}catch(_){return false;}
}
// Cooperative cancellation for model data acquisition and the native probe.
// Like Avalonia R99, only validated completed files are registered; partial
// downloads are retained for the next Range request.
class _SetupCancel {
 bool cancelled=false;HttpClient? client;File? marker;
 void stop(){cancelled=true;client?.close(force:true);try{marker?.writeAsStringSync('cancel',flush:true);}catch(_){/* discard probe result even if marker creation fails */}}
 void check(){if(cancelled)throw StateError('環境導入を中断しました');}
}
Future<File> _fetch(Directory root,String name,void Function(String) report,_SetupCancel cancel)=>
 retrySetupTransfer(()=>_fetchOnce(root,name,report,cancel),check:cancel.check,report:report);
Future<File> _fetchOnce(Directory root,String name,void Function(String) report,_SetupCancel cancel)async{
 cancel.check();
 final spec=_models[name]!,target=_model(root,name);if(await _valid(target,name)){cancel.check();return target;}
 if(await FileSystemEntity.type(target.path,followLinks:false)==FileSystemEntityType.link)throw StateError('不正なモデルリンク');
 final part=File('${target.path}.part');final type=await FileSystemEntity.type(part.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('不正な途中ファイル');
 var offset=await part.exists()?await part.length():0;if(offset>spec.$1){await part.delete();offset=0;}
 if(offset<spec.$1){
  final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;
  cancel.client=client;
  try{
   cancel.check();final initial=Uri.parse('https://huggingface.co/ggerganov/whisper.cpp/resolve/$_revision/ggml-$name.bin');var uri=initial;HttpClientResponse? response;
   for(var i=0;i<=6;i++){
    cancel.check();
    if(uri.scheme!='https'||!_hosts.contains(uri.host)||uri.port!=443||uri.userInfo.isNotEmpty||(uri.host==initial.host&&uri.path!=initial.path))throw StateError('モデル配布先が許可範囲外');
    final request=await client.getUrl(uri).timeout(const Duration(seconds:30));request.followRedirects=false;request.headers.set('Accept-Encoding','identity');if(offset>0)request.headers.set('Range','bytes=$offset-');
    final r=await request.close().timeout(const Duration(seconds:30));if([301,302,303,307,308].contains(r.statusCode)){final location=r.headers.value('location');if(location==null||i==6)throw StateError('モデル転送先不正');await r.drain<void>().timeout(const Duration(seconds:10));uri=uri.resolve(location);continue;}response=r;break;
   }
   final r=response;if(r==null)throw StateError('モデル応答なし');
   if(r.statusCode==206){if(r.headers.value('content-range')!='bytes $offset-${spec.$1-1}/${spec.$1}')throw StateError('モデル再開位置不一致');}
   else if(r.statusCode==200){offset=0;}else{if(r.statusCode==416&&offset>0)await part.delete();throw SetupHttpError('モデル',r.statusCode);}
   if(r.contentLength>=0&&r.contentLength!=spec.$1-offset)throw StateError('モデル応答容量不一致');
   final out=await part.open(mode:offset==0?FileMode.write:FileMode.append);var count=offset,last=-1;
   try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if(count>spec.$1)throw StateError('モデル容量上限');await out.writeFrom(bytes);final pct=count*100~/spec.$1;if(pct!=last){last=pct;report('モデル取得中 $pct%');}}await out.flush();}finally{await out.close();}
   if(count!=spec.$1)throw const SetupIncompleteTransfer('取得未完了・次回再開可能');
  }finally{cancel.client=null;client.close(force:true);}
 }
 cancel.check();if(!await _valid(part,name)){if(await part.exists())await part.delete();throw StateError('モデルSHA-256不一致');}
 cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);
}
int _nativeRun(String model,String wav,String result,String cancel,bool gpu,String language){
 final lib=gpu?platform.openBundledWhisperGpu530():platform.openBundledWhisper();if(lib.lookupFunction<Int32 Function(),int Function()>('avs_whisper_job272_abi')()!=272)throw StateError('Whisper ABI不一致');
 if(gpu&&lib.lookupFunction<Int32 Function(),int Function()>('avs_whisper_gpu530_abi')()!=530)throw StateError('Whisper GPU ABI不一致');
 final args=[model,wav,result,cancel].map((s)=>s.toNativeUtf8()).toList();
 try{
  if(language=='auto'){
   final run=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>)>(gpu?'avs_whisper_gpu530':'avs_whisper_job272');
   return run(args[0],args[1],args[2],args[3]);
  }
  final symbol=gpu?'avs_whisper_gpu797':'avs_whisper_job797';
  if(!lib.providesSymbol(symbol))throw UnsupportedError('言語指定には新しいWhisperアダプターを含む再ビルドが必要です');
  final lang=language.toNativeUtf8();
  try{
   final run=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>)>(symbol);
   return run(args[0],args[1],args[2],args[3],lang);
  }finally{malloc.free(lang);}
 }finally{for(final p in args)malloc.free(p);}
}
Future<Object?> _infer(File model,Directory job,String wav,String cancel,{required bool gpu,String language='auto'})async{
 final output='${job.path}/transcript.json',path=model.path;final rc=await inferenceMemory.runModel(InferenceWork.whisper,await model.length(),()=>Isolate.run(()=>_nativeRun(path,wav,output,cancel,gpu,language)),check:(){if(File(cancel).existsSync())throw StateError('文字起こしを中断しました');});
 if(rc==1)throw StateError('文字起こしを中断しました');if(rc==-31)throw StateError('指定言語には多言語Whisperモデルが必要です');if(rc==-29)throw StateError('指定GPUが利用できません');if(rc==-30)throw StateError('WhisperモデルのGPU演算完了を確認できません');if(rc!=0)throw StateError('同梱Whisper実行失敗 $rc（0.1～300秒 PCM16 16kHz mono）');
 final result=File(output);if(await result.length()>8*1024*1024)throw const FormatException('Whisper出力上限');return jsonDecode(await result.readAsString());
}
Future<(String,Object?)> transcribeBundledWhisper(Directory job,File cancel,{String language='auto'})async{
 if(_busy)throw StateError('同梱Whisper処理中');_busy=true;
 try{final root=await _root(),selection=await _selected(root);if(selection==null)throw StateError('設定でWhisperモデルを導入してください');final model=_selectionModel(root,selection);void check(){if(cancel.existsSync())throw StateError('文字起こしを中断しました');}check();if(!await _validSelection(model,selection,check:check))throw StateError('設定でWhisperモデルを再検査してください');
 final gpu=await _gpuSelected(root);final result=await _infer(model,job,'${job.path}/audio.wav',cancel.path,gpu:gpu,language:language);check();if(!await _validSelection(model,selection,check:check))throw StateError('推論後のモデル改変');check();final name=selection['name']=='local'?whisperLocalSpec542(selection['model'])['sha']:selection['name'];return (gpu||selection['name']=='local'?'whisper-$name-${gpu?bundledWhisperGpuName:"cpu"}':'whisper-$name',result);
 }finally{_busy=false;}
}
Future<bool> setupBundledWhisper(BuildContext context,{bool automatic=false,bool? requestedGpu})async{
 if(!bundledWhisperAvailable)return false;
 try{return await environmentTasks.run<bool>('whisper.model',(report)async{
  final selectionRoot=await _root();Map<String,dynamic>? previous;try{previous=await _selected(selectionRoot);}catch(_){if(automatic)rethrow;}
  if(automatic&&previous==null&&await FileSystemEntity.type('${selectionRoot.path}/model-selection.json',followLinks:false)!=FileSystemEntityType.notFound)throw StateError('Whisper選択記録不正・手持ちモデルを再選択してください');
  final name=automatic?((previous?['name'] as String?)??'tiny'):await showDialog<String>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:const Text('同梱Whisperモデルの導入'),content:const Text('固定多言語モデル（MIT）または手持ちのWhisper GGML (.bin) を選択します。手持ちモデルはアプリ内にコピーし、対応形式と実推論を検査します。tiny 約78 MB、base 約148 MB。SHA-256照合と無音PCMで推論起動を検査します。通信障害時は最大2回再試行し、破損モデルは検証済みデータへ交換します。単一推論は最大300秒、解析ドックは最大60分を分割処理します。'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.tonal(onPressed:()=>Navigator.pop(c,'tiny'),child:const Text('tiny')),FilledButton(onPressed:()=>Navigator.pop(c,'base'),child:const Text('base')),TextButton(onPressed:()=>Navigator.pop(c,'local'),child:const Text('手持ちモデル'))]));
  if(name==null||!context.mounted)return null;XFile? picked;if(name=='local'&&!automatic){picked=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Whisper GGML',extensions:['bin'],uniformTypeIdentifiers:['public.data'])]);if(picked==null||!context.mounted)return null;}final gpu=requestedGpu??await _gpuSelected(await _root());if(gpu&&!bundledWhisperGpuAvailable)throw StateError('指定GPUが利用できません');if(_busy)throw StateError('同梱Whisper処理中');_busy=true;Directory? job;File? pending;final cancel=_SetupCancel();
  environmentTasks.setCancellation('whisper.model',cancel.stop);
  try{final root=await _root();await root.create(recursive:true);final selection=<String,dynamic>{'abi':272,'name':name,'backend':gpu?bundledWhisperGpuName:'cpu'};
   if(name=='local'){selection['model']=picked!=null?await stageLocalAiModel(picked,root,report,cancel.check,extension:'bin'):whisperLocalSpec542(previous?['model']);}
   final model=name=='local'?_selectionModel(root,selection):await _fetch(root,name,report,cancel);if(!await _validSelection(model,selection,check:cancel.check))throw StateError('モデル改変・再選択してください');cancel.check();job=await Directory.systemTemp.createTemp('avs-whisper-probe-');
   final wav=File('${job.path}/probe.wav');final pcm=ByteData(32044);void tag(int offset,String value){for(var i=0;i<value.length;i++)pcm.setUint8(offset+i,value.codeUnitAt(i));}tag(0,'RIFF');pcm.setUint32(4,32036,Endian.little);tag(8,'WAVE');tag(12,'fmt ');pcm.setUint32(16,16,Endian.little);pcm.setUint16(20,1,Endian.little);pcm.setUint16(22,1,Endian.little);pcm.setUint32(24,16000,Endian.little);pcm.setUint32(28,32000,Endian.little);pcm.setUint16(32,2,Endian.little);pcm.setUint16(34,16,Endian.little);tag(36,'data');pcm.setUint32(40,32000,Endian.little);await wav.writeAsBytes(pcm.buffer.asUint8List(),flush:true);
   cancel.marker=File('${job.path}/cancel');cancel.check();report('${gpu?bundledWhisperGpuName.toUpperCase():"CPU"}モデル読み込み・推論検査');final result=await _infer(model,job,wav.path,cancel.marker!.path,gpu:gpu);cancel.check();if(result is! Map||result['segments'] is! List)throw StateError('Whisper検査結果不正');if(!await _validSelection(model,selection,check:cancel.check))throw StateError('モデル検査後の改変');
   cancel.check();
   pending=File('${root.path}/.selection-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(jsonEncode(selection),flush:true);cancel.check();environmentTasks.setCancellation('whisper.model',null);await pending.rename('${root.path}/model-selection.json');return true;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation('whisper.model',null);try{if(pending!=null&&await pending.exists())await pending.delete();if(job!=null)await job.delete(recursive:true);}finally{_busy=false;}}
 },readyMessage:'同梱Whisper・モデル推論起動検査成功')==true;}catch(_){return false;}
}
