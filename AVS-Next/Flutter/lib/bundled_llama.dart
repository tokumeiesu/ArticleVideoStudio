import 'avs_language822.dart';
import 'package:file_selector/file_selector.dart';
import 'local_gguf322.dart';
import 'environment_transfer_recovery.dart';
import 'inference_memory.dart';
// Mobile LLM: fixed b6500 executable in application, data-only GGUF acquisition.
// R139/llama_job descriptor and 273 resumable acquisition contracts.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'platform/native_library.dart' as platform;
import 'environment_tasks.dart';

const _hosts={'huggingface.co','cdn-lfs-us-1.hf.co','cdn-lfs-eu-1.hf.co','us.aws.cdn.hf.co','us.gcp.cdn.hf.co','cas-bridge.xethub.hf.co','cas-bridge.xethub-eu.hf.co'};
const _repo='bartowski/Qwen_Qwen3-0.6B-GGUF';
const _file='Qwen_Qwen3-0.6B-Q4_K_M.gguf';
// b6500 predates Qwen3.5; do not offer those desktop candidates here.
const mobileLlamaEnvironment='llama.model';
int _abi()=>platform.openBundledLlama().lookupFunction<Int32 Function(),int Function()>('avs_llama_job274_abi')();
bool get bundledLlamaAvailable {try{return _abi()==274;}catch(_){return false;}}
bool get bundledLlamaGpu529Available {try{return platform.openBundledLlamaGpu529().lookupFunction<Int32 Function(),int Function()>('avs_llama_gpu529_abi')()==529;}catch(_){return false;}}
String get bundledLlamaGpu529Name=>platform.bundledWhisperGpu530Name;
bool _extended551(DynamicLibrary lib){try{return lib.lookupFunction<Int32 Function(),int Function()>('avs_llama_context551_abi')()==551;}catch(_){return false;}}
// Conservative UI limit if either available mobile route is still on an old binary.
int get bundledLlamaOutputLimit{try{return _extended551(platform.openBundledLlama())&&(!bundledLlamaGpu529Available||_extended551(platform.openBundledLlamaGpu529()))?4096:512;}catch(_){return 512;}}
bool _busy=false;
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/llama/bundled274');
Map<String,dynamic> _validate(Object? value){
 if(value is Map&&value['source']=='local'){
  if(value.length!=4||value['file'] is! String||!(value['file'] as String).toLowerCase().endsWith('.gguf')||value['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(value['sha'] as String)||value['size'] is! int||value['size']<24)throw const FormatException('ローカルGGUF記録不正');
  return Map<String,dynamic>.from(value);
 }

 if(value is! Map||value['repo']!=_repo||value['file']!=_file||value['license']!='apache-2.0'||value['revision'] is! String||!RegExp(r'^[0-9a-f]{40}$').hasMatch(value['revision'] as String)||value['sha'] is! String||!RegExp(r'^[0-9a-f]{64}$').hasMatch(value['sha'] as String)||value['size'] is! int||value['size']<24)throw const FormatException('GGUF配布情報不正');
 return Map<String,dynamic>.from(value);
}
Map<String,dynamic> _descriptor(Object? raw){
 if(raw is! Map||raw['id']!=_repo||(raw['private']??false)!=false||(raw['gated']??false)!=false||(raw['disabled']??false)!=false||raw['siblings'] is! List)throw const FormatException('公開モデル配布情報不正');
 final rows=(raw['siblings'] as List).where((r)=>r is Map&&r['rfilename']==_file).toList();
 if(rows.length!=1||rows.single['lfs'] is! Map||raw['cardData'] is! Map)throw const FormatException('固定GGUF情報なし');
 final lfs=rows.single['lfs'] as Map;
 return _validate({'repo':_repo,'file':_file,'license':raw['cardData']['license'],'revision':raw['sha'],'sha':lfs['sha256'],'size':lfs['size']});
}
File _model(Directory root,Map<String,dynamic> spec)=>File('${root.path}/${spec['sha']}.gguf');
Future<bool> _valid(File file,Map<String,dynamic> spec)async{
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=spec['size'])return false;
 final f=await file.open();try{if(ascii.decode(await f.read(4),allowInvalid:true)!='GGUF')return false;}finally{await f.close();}
 return (await sha256.bind(file.openRead()).first).toString()==spec['sha'];
}
Future<Map<String,dynamic>?> _selected(Directory root)async{
 try{final f=File('${root.path}/model-selection.json');if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()>16384)return null;
 final record=jsonDecode(await f.readAsString());if(record is! Map||record['abi']!=274)return null;return _validate(record['model']);}catch(_){return null;}
}
Future<bool> _gpuSelected(Directory root)async{
 final f=File('${root.path}/model-selection.json');if(!await f.exists())return false;
 if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()>16384)throw const FormatException('LLM選択記録不正');
 final record=jsonDecode(await f.readAsString());if(record is! Map||record['abi']!=274)throw const FormatException('LLM選択記録不正');
 final backend=record['backend']??'cpu';if(backend=='cpu')return false;
 if(backend!=bundledLlamaGpu529Name)throw StateError('保存されたLLM演算器はこのOSで利用できません');
 return true;
}
Future<String?> bundledLlamaModelName()async{try{final root=await _root(),spec=await _selected(root);return spec!=null&&await FileSystemEntity.type(_model(root,spec).path,followLinks:false)==FileSystemEntityType.file&&await _model(root,spec).length()==spec['size']?spec['file'] as String:null;}catch(_){return null;}}
Future<Map<String,dynamic>> _discover(MobileLlamaCancel cancel,void Function(String) report)=>
 retrySetupTransfer(()=>_discoverOnce(cancel),check:cancel.check,report:report);
Future<Map<String,dynamic>> _discoverOnce(MobileLlamaCancel cancel)async{
 cancel.check();final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{final req=await client.getUrl(Uri.https('huggingface.co','/api/models/$_repo',{'blobs':'true'})).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');final r=await req.close().timeout(const Duration(seconds:30));if(r.statusCode!=200)throw SetupHttpError('GGUF metadata',r.statusCode);final data=<int>[];await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();if(data.length+bytes.length>8*1024*1024)throw const FormatException('GGUF metadata上限');data.addAll(bytes);}cancel.check();return _descriptor(jsonDecode(utf8.decode(data)));}finally{cancel.client=null;client.close(force:true);}
}
class MobileLlamaCancel {
 bool cancelled=false;HttpClient? client;File? marker;
 void stop(){cancelled=true;client?.close(force:true);try{marker?.writeAsStringSync('cancel',flush:true);}catch(_){/* discard probe result even if marker creation fails */}}
 void check(){if(cancelled)throw StateError('環境導入を中断しました');}
}
Future<File> _fetch(Directory root,Map<String,dynamic> spec,void Function(String) report,MobileLlamaCancel cancel)=>
 retrySetupTransfer(()=>_fetchOnce(root,spec,report,cancel),check:cancel.check,report:report);
Future<File> _fetchOnce(Directory root,Map<String,dynamic> spec,void Function(String) report,MobileLlamaCancel cancel)async{
 cancel.check();
 final target=_model(root,spec);if(await _valid(target,spec)){cancel.check();return target;}
 if(await FileSystemEntity.type(target.path,followLinks:false)==FileSystemEntityType.link)throw StateError('不正なモデルリンク');
 final part=File('${target.path}.part');final type=await FileSystemEntity.type(part.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('不正な途中ファイル');
 var offset=await part.exists()?await part.length():0;if(offset>(spec['size'] as int)){await part.delete();offset=0;}
 if(offset<(spec['size'] as int)){
  final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;
  cancel.client=client;
  try{
   cancel.check();final initial=Uri.https('huggingface.co','/$_repo/resolve/${spec['revision']}/$_file');var uri=initial;HttpClientResponse? response;
   for(var i=0;i<=6;i++){
    cancel.check();
    if(uri.scheme!='https'||!_hosts.contains(uri.host)||uri.port!=443||uri.userInfo.isNotEmpty||(uri.host==initial.host&&uri.path!=initial.path))throw StateError('モデル配布先が許可範囲外');
    final request=await client.getUrl(uri).timeout(const Duration(seconds:30));request.followRedirects=false;request.headers.set('Accept-Encoding','identity');if(offset>0)request.headers.set('Range','bytes=$offset-');
    final r=await request.close().timeout(const Duration(seconds:30));if([301,302,303,307,308].contains(r.statusCode)){final location=r.headers.value('location');if(location==null||i==6)throw StateError('モデル転送先不正');await r.drain<void>().timeout(const Duration(seconds:10));uri=uri.resolve(location);continue;}response=r;break;
   }
   final r=response;if(r==null)throw StateError('モデル応答なし');
   if(r.statusCode==206){if(r.headers.value('content-range')!='bytes $offset-${(spec['size'] as int)-1}/${(spec['size'] as int)}')throw StateError('モデル再開位置不一致');}
   else if(r.statusCode==200){offset=0;}else{if(r.statusCode==416&&offset>0)await part.delete();throw SetupHttpError('モデル',r.statusCode);}
   if(r.contentLength>=0&&r.contentLength!=(spec['size'] as int)-offset)throw StateError('モデル応答容量不一致');
   final out=await part.open(mode:offset==0?FileMode.write:FileMode.append);var count=offset,last=-1;
   try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if(count>(spec['size'] as int))throw StateError('モデル容量上限');await out.writeFrom(bytes);final pct=count*100~/(spec['size'] as int);if(pct!=last){last=pct;report('モデル取得中 $pct%');}}await out.flush();}finally{await out.close();}
   if(count!=(spec['size'] as int))throw const SetupIncompleteTransfer('取得未完了・次回再開可能');
  }finally{cancel.client=null;client.close(force:true);}
 }
 cancel.check();if(!await _valid(part,spec)){if(await part.exists())await part.delete();throw StateError('モデルSHA-256不一致');}
 cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);
}
int _nativeRun(String model,String system,String prompt,String result,String cancel,int limit,bool gpu){
 final lib=gpu?platform.openBundledLlamaGpu529():platform.openBundledLlama();if(lib.lookupFunction<Int32 Function(),int Function()>('avs_llama_job274_abi')()!=274)throw StateError('LLM ABI不一致');
 if(gpu&&lib.lookupFunction<Int32 Function(),int Function()>('avs_llama_gpu529_abi')()!=529)throw StateError('LLM GPU ABI不一致');
 if(_extended551(lib)){
  final run=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int,int)>('avs_llama_context551');
  final args=[model,system,prompt,result,cancel].map((s)=>s.toNativeUtf8()).toList();try{return run(args[0],args[1],args[2],args[3],args[4],limit,gpu?1:0);}finally{for(final p in args)malloc.free(p);}
 }
 if(limit>512)throw StateError('旧同梱LLM・新ABI 551を含むアプリの再ビルドが必要です');
 final run=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>,int)>(gpu?'avs_llama_gpu529':'avs_llama_job274');
 final args=[model,system,prompt,result,cancel].map((s)=>s.toNativeUtf8()).toList();try{return run(args[0],args[1],args[2],args[3],args[4],limit);}finally{for(final p in args)malloc.free(p);}
}
Future<String> _infer(File model,Directory job,String system,String prompt,int limit,MobileLlamaCancel cancel,{bool probe=false,bool gpu=false})async{
 if(system.contains('\u0000')||prompt.contains('\u0000')||utf8.encode(system).length+utf8.encode(prompt).length>262000)throw const FormatException('入力容量上限');
 final path=model.path,output='${job.path}/result.txt',marker='${job.path}/cancel';cancel.marker=File(marker);cancel.check();
 final input='$prompt\n/no_think';
 final rc=gpu?await inferenceMemory.runExclusiveSetup('LLM ${bundledLlamaGpu529Name.toUpperCase()}',()=>Isolate.run(()=>_nativeRun(path,system,input,output,marker,limit,gpu)),check:cancel.check):await inferenceMemory.runModel(InferenceWork.llm,await model.length(),()=>Isolate.run(()=>_nativeRun(path,system,input,output,marker,limit,gpu)),check:cancel.check);cancel.check();
 if(rc==-12)throw const FormatException('LLMが不正な文字列を生成しました');if(rc==-30)throw StateError('GPU行列演算の完了を確認できません');if(rc==-29)throw StateError('指定GPUが利用できません。CPUへ自動変更しません');if(rc==-6)throw StateError('モバイルLLMのコンテキスト上限${bundledLlamaOutputLimit==4096?16384:4096}・資料を短くしてください');if(rc==-24)throw StateError('旧同梱LLMの容量制限。アプリを再ビルドしてください');if(rc==1&&!probe)throw StateError('生成${limit}トークン上限・出力打ち切り（自動再生成しません）');if(rc!=0&&rc!=1)throw StateError('同梱LLM推論失敗 $rc');
 final f=File(output);if(await f.length()>196608)throw const FormatException('出力上限');var text=(await f.readAsString()).trim();text=text.replaceFirst(RegExp(r'^<think>\s*</think>\s*'),'').trim();if(text.isEmpty||(!probe&&(text.contains('<think>')||text.contains('</think>'))))throw const FormatException('LLM出力不完全');return text;
}
Future<Object?> completeBundledLlama(Object body,MobileLlamaCancel cancel,void Function(String) report)async{
 if(_busy)throw StateError('同梱LLM処理中');_busy=true;Directory? job;
 try{cancel.check();if(body is! Map||body['max_tokens'] is! int||body['max_tokens']<1||body['max_tokens']>bundledLlamaOutputLimit||body['messages'] is! List)throw FormatException('モバイル生成上限${bundledLlamaOutputLimit}トークン');final messages=body['messages'] as List;if(messages.length!=2||messages[0] is! Map||messages[1] is! Map||messages[0]['role']!='system'||messages[1]['role']!='user'||messages[0]['content'] is! String||messages[1]['content'] is! String)throw const FormatException('テキスト推論要求不正');
 final root=await _root(),spec=await _selected(root);if(spec==null||!await _valid(_model(root,spec),spec))throw StateError('設定で内蔵LLMモデルを再検査してください');cancel.check();job=await Directory.systemTemp.createTemp('avs-mobile-llm-');final gpu=await _gpuSelected(root);report('内蔵${gpu?bundledLlamaGpu529Name.toUpperCase():"CPU"}モデル読込・生成');final text=await _infer(_model(root,spec),job,messages[0]['content'] as String,messages[1]['content'] as String,body['max_tokens'] as int,cancel,gpu:gpu);return {'choices':[{'message':{'content':text},'finish_reason':'stop'}]};
 }finally{try{if(job!=null)await job.delete(recursive:true);}finally{_busy=false;}}
}
Future<bool> setupBundledLlama(BuildContext context,{bool? requestedGpu})async{
 if(!bundledLlamaAvailable)return false;
 try{final gpu=requestedGpu??await _gpuSelected(await _root());if(gpu&&!bundledLlamaGpu529Available)return false;if(!context.mounted)return false;
 return await environmentTasks.run<bool>(mobileLlamaEnvironment,(report)async{
 final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.90ff525383822253')),content:Text(avsFormat822(context,'format.230ae2fb28c123b7',{'v1': (gpu ? bundledLlamaGpu529Name.toUpperCase() : "CPU").toString(), 'v2': (bundledLlamaOutputLimit == 4096 ? 16384 : 4096).toString(), 'v3': (bundledLlamaOutputLimit).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a25f5322d6173609')))]));
 if(approved!=true||!context.mounted)return null;if(_busy)throw StateError('同梱LLM処理中');_busy=true;final cancel=MobileLlamaCancel();Directory? job;File? pending;environmentTasks.setCancellation(mobileLlamaEnvironment,cancel.stop);
 try{final root=await _root();await root.create(recursive:true);final spec=await _selected(root)??await _discover(cancel,report);final model=spec['source']=='local'?_model(root,spec):await _fetch(root,spec,report,cancel);if(!await _valid(model,spec))throw StateError('モデル改変・再選択してください');cancel.check();job=await Directory.systemTemp.createTemp('avs-mobile-llm-probe-');report('${gpu?bundledLlamaGpu529Name.toUpperCase():"CPU"}モデル読み込み・推論検査');await _infer(model,job,'短い応答を返してください。','こんにちは',32,cancel,probe:true,gpu:gpu);cancel.check();if(!await _valid(model,spec))throw StateError('検査後のモデル改変');cancel.check();pending=File('${root.path}/.selection-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(jsonEncode({'abi':274,'model':spec,'backend':gpu?bundledLlamaGpu529Name:'cpu'}),flush:true);cancel.check();environmentTasks.setCancellation(mobileLlamaEnvironment,null);await pending.rename('${root.path}/model-selection.json');return true;
 }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(mobileLlamaEnvironment,null);try{if(pending!=null&&await pending.exists())await pending.delete();if(job!=null)await job.delete(recursive:true);}finally{_busy=false;}}
 },readyMessage:'同梱${gpu?bundledLlamaGpu529Name.toUpperCase():"CPU"} LLM・モデル推論検査成功（演算使用率は未測定）')==true;}catch(_){return false;}
}

Future<bool> importBundledLocalLlama(BuildContext context,XFile picked)async{
 if(!bundledLlamaAvailable)return false;
 try{return await environmentTasks.run<bool>(mobileLlamaEnvironment,(report)async{
   if(_busy)throw StateError('同梱LLM処理中');_busy=true;final cancel=MobileLlamaCancel();Directory? job;File? pending;
   environmentTasks.setCancellation(mobileLlamaEnvironment,cancel.stop);
   try{final root=await _root();final gpu=await _gpuSelected(root);if(gpu&&!bundledLlamaGpu529Available)throw StateError('指定GPUが利用できません');final spec=await stageLocalGguf(picked,root,report,cancel.check);final model=_model(root,spec);
     job=await Directory.systemTemp.createTemp('avs-mobile-llm-import-');report('${gpu?bundledLlamaGpu529Name.toUpperCase():"CPU"}モデル読込・推論検査');await _infer(model,job,'短い応答を返してください。','こんにちは',32,cancel,probe:true,gpu:gpu);cancel.check();if(!await _valid(model,spec))throw StateError('検査後のモデル改変');
     pending=File('${root.path}/.selection-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(jsonEncode({'abi':274,'model':spec,'backend':gpu?bundledLlamaGpu529Name:'cpu'}),flush:true);cancel.check();await pending.rename('${root.path}/model-selection.json');return true;
   }finally{environmentTasks.setCancellation(mobileLlamaEnvironment,null);try{if(pending!=null&&await pending.exists())await pending.delete();if(job!=null)await job.delete(recursive:true);}finally{_busy=false;}}
 })==true;}catch(_){return false;}
}
