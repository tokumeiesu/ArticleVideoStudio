import 'avs_language822.dart';
import 'aivmx_inspection826.dart';
import 'aivis_hub591.dart';
import 'aivis_dialogue796.dart';
import 'environment_aivis.dart';
import 'environment_aivis_execution.dart';
import 'environment_transfer_recovery.dart';
import 'inference_memory.dart';
// Foundation StudioAivisOnnx343.Frontend: Japanese frontend and fixed BERT data preparation.
// Model data preparation, BERT inference and approved local AIVMX acoustic execution.
import 'dart:convert';
import 'dart:io';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:file_selector/file_selector.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'bundled_voice.dart';
import 'embedded_ai_runtime.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

const aivisFrontendEnvironment='aivis.mobile.frontend';
const aivisBertEnvironment='aivis.mobile.bert';
const _revision='5e5cc2b628d083d0a815c4d4a4c3fe84a414f8ed';
const _repo='tsukumijima/deberta-v2-large-japanese-char-wwm-onnx';
const _bertHash='c5c880ef4bd0d3308ec6503a8728efae920bc5c5a984de4f76fc3d0ad518a2ec';
const _bertMax=1400*1024*1024;
const _hosts={'huggingface.co','cdn-lfs-us-1.hf.co','cdn-lfs-eu-1.hf.co','us.aws.cdn.hf.co','us.gcp.cdn.hf.co','cas-bridge.xethub.hf.co','cas-bridge.xethub-eu.hf.co'};
bool get bundledAivisFrontendAvailable=>bundledWorkflowAvailable&&bundledVoiceAvailable;
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/aivis-bert/$_revision');

// The old frontend calls actual Open JTalk and accepts a limited reading fallback.
// Use VOICEVOX CORE's accent_phrases, not guessed kana/phonemes or zero BERT features.
Future<List<Map<String,dynamic>>> prepareBundledAivisPlans(String text,bool addBlank,BundledVoiceCancel cancel)async{
 cancel.check();final split=await runBundledAivisFrontend({'op':'jp_segments','text':text});
 final result=<Map<String,dynamic>>[];
 for(final part in split['parts'] as List){
  cancel.check();final clause=part['text'] as String;
  final query=await executeBundledVoice('query',style:3,text:clause,cancel:cancel);
  final plan=await runBundledAivisFrontend({'op':'jp_reading_plan','text':clause,'phrases':jsonDecode(utf8.decode(query)),'add_blank':addBlank});
  cancel.check();if(plan['ok']!=true||plan['phones'] is! List||plan['repeats'] is! List)throw const FormatException('JP-Extra解析失敗');
  result.add({...plan,'pause_ms':part['pause_ms']});
 }
 return result;
}
Future<bool> setupBundledAivisFrontend(BuildContext context)async{
 if(!bundledAivisFrontendAvailable)return false;
 if(!await bundledVoicePresent()){if(!context.mounted||!await setupBundledVoice(context))return false;}
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(aivisFrontendEnvironment,(report)async{
  final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisFrontendEnvironment,cancel.stop);
  try{report('内蔵CPython・Open JTalk日本語解析検査');for(final blank in [false,true]){
    final plans=await prepareBundledAivisPlans('こんにちは。',blank,cancel);if(plans.length!=1)throw StateError('発話分割検査失敗');final p=plans.single;
    if((p['phones'] as List).length!=(p['tones'] as List).length||(p['phones'] as List).length!=(p['language'] as List).length||(p['repeats'] as List).fold<int>(0,(n,x)=>n+(x as int))!=(p['phones'] as List).length)throw StateError('JP-Extra音素・BERT対応検査失敗');
   }cancel.check();return true;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisFrontendEnvironment,null);}
 },readyMessage:'日本語音素・アクセント解析検査成功（BERT推論・AIVMX合成未接続）')==true;}catch(_){return false;}
}
Future<bool> _valid(File f,String hash,int? limit)async=>await FileSystemEntity.type(f.path,followLinks:false)==FileSystemEntityType.file&&await f.length()>0&&(limit==null||await f.length()<=limit)&&(await sha256.bind(f.openRead()).first).toString()==hash;
Future<String> _digest(File f)async=>(await sha256.bind(f.openRead()).first).toString();
// Check the old tokenizer contract in the same private CPython as the frontend.
Future<Map<String,dynamic>> prepareBundledAivisBertTokens(File tokenizer,Map<String,dynamic> plan)async{
 if(await FileSystemEntity.type(tokenizer.path,followLinks:false)!=FileSystemEntityType.file||await tokenizer.length()>1024*1024)throw const FormatException('トークナイザー容量不正');
 return runBundledAivisFrontend({'op':'bert_token_plan','tokenizer':await tokenizer.readAsString(),'plan':plan});
}
Future<void> _checkTokenizer(File f)async{
 final plan=await runBundledAivisFrontend({'op':'jp_reading_plan','text':'あ。','phrases':[{'accent':1,'moras':[{'text':'ア','consonant':null,'vowel':'a'}],'pause_mora':null}],'add_blank':true});
 final result=await prepareBundledAivisBertTokens(f,plan);if(result['vocab_size']!=22012||result['input_ids'] is! List||result['phone_count']!=(plan['phones'] as List).length)throw StateError('BERT文字対応検査失敗');
}
// Same bounded Range, redirect and SHA contract as the existing mobile VVM downloader.
// BERT is fixed by the upstream SHA-256. Tokenizer is pinned by revision, locally recorded
// (legacy first-use trust); it is downloaded from scratch and structurally validated.
Future<File> _fetch(Directory root,String name,String? hash,int limit,BundledVoiceCancel cancel,void Function(String) report)=>
 retrySetupTransfer(()=>_fetchOnce(root,name,hash,limit,cancel,report),check:cancel.check,report:report);
Future<File> _fetchOnce(Directory root,String name,String? hash,int limit,BundledVoiceCancel cancel,void Function(String) report)async{
 cancel.check();final target=File('${root.path}/$name'),part=File('${root.path}/$name.part');
 for(final f in [target,part]){final type=await FileSystemEntity.type(f.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('BERT保存先不正');}
 if(hash!=null&&await _valid(target,hash,limit))return target;
 if(hash==null&&await part.exists())await part.delete();
 if(hash!=null&&await _valid(part,hash,limit)){cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);}
 var offset=await part.exists()?await part.length():0;if(offset>=limit){await part.delete();offset=0;}
 final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{
  final initial=Uri.https('huggingface.co','/$_repo/resolve/$_revision/$name');var uri=initial;HttpClientResponse? response;
  for(var i=0;i<=6;i++){
   cancel.check();if(uri.scheme!='https'||!_hosts.contains(uri.host)||uri.port!=443||uri.userInfo.isNotEmpty||(uri.host==initial.host&&uri.path!=initial.path))throw StateError('BERT配布先不正');
   final req=await client.getUrl(uri).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');if(offset>0)req.headers.set('Range','bytes=$offset-');
   final r=await req.close().timeout(const Duration(seconds:30));if([301,302,303,307,308].contains(r.statusCode)){final loc=r.headers.value('location');if(loc==null||i==6)throw StateError('BERT転送不正');await r.drain<void>().timeout(const Duration(seconds:10));uri=uri.resolve(loc);continue;}response=r;break;
  }
  final r=response;if(r==null)throw StateError('BERT応答なし');int total;
  if(r.statusCode==206){final m=RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(r.headers.value('content-range')??'');if(offset<=0||m==null||int.parse(m[1]!)!=offset||int.parse(m[2]!)+1!=int.parse(m[3]!))throw StateError('BERT再開位置不一致');total=int.parse(m[3]!);}
  else if(r.statusCode==200){offset=0;total=r.contentLength;}
  else {if(r.statusCode==416&&offset>0)await part.delete();throw SetupHttpError('BERT',r.statusCode);}
  if(total<=offset||total>limit||(r.contentLength>=0&&r.contentLength!=total-offset))throw StateError('BERT容量不正');
  final out=await part.open(mode:offset==0?FileMode.write:FileMode.append);var count=offset,last=-1;
  try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if(count>total)throw StateError('BERT容量超過');await out.writeFrom(bytes);final pct=count*100~/total;if(pct!=last){last=pct;report('$name 取得中 $pct%');}}await out.flush();}finally{await out.close();}
  if(count!=total)throw const SetupIncompleteTransfer('取得未完了・再開可能');
 }finally{cancel.client=null;client.close(force:true);}
 cancel.check();if(hash!=null&&!await _valid(part,hash,limit)){await part.delete();throw StateError('BERT SHA-256不一致');}
 if(hash==null)await _checkTokenizer(part);cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);
}
Future<String?> _tokenizerHash(Directory root)async{try{final f=File('${root.path}/tokenizer.sha256');if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()!=64)return null;final hash=await f.readAsString();return RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)?hash:null;}catch(_){return null;}}
Future<bool> setupBundledAivisBert(BuildContext context,{bool approvedWithAivisModel=false})async{
 if(!bundledAivisFrontendAvailable)return false;
 try{return await environmentTasks.run<bool>(aivisBertEnvironment,(report)async{
  final approved=approvedWithAivisModel||(await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.e0d54fdf97f0279c')),content: Text(avsMessage822(context,'gui.28d305faeff28192')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.98c5ce89799b6aa0')))])))==true;
  if(!approved||!context.mounted)return null;
  final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisBertEnvironment,cancel.stop);File? pending;
  try{final root=await _root();await root.create(recursive:true);final tok=File('${root.path}/tokenizer.json');final recorded=await _tokenizerHash(root);
   if(recorded==null||!await _valid(tok,recorded,1024*1024))await _fetch(root,'tokenizer.json',null,1024*1024,cancel,report);
   await _checkTokenizer(tok);final tokenHash=await _digest(tok);cancel.check();
   await _fetch(root,'model.onnx',_bertHash,_bertMax,cancel,report);cancel.check();if(!await _valid(tok,tokenHash,1024*1024))throw StateError('トークナイザー改変');
   environmentTasks.setCancellation(aivisBertEnvironment,null);pending=File('${root.path}/.tokenizer-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(tokenHash,flush:true);await pending.rename('${root.path}/tokenizer.sha256');return true;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisBertEnvironment,null);if(pending!=null&&await pending.exists())await pending.delete();}
 },readyMessage:'BERTデータ・語彙検査成功（ONNX推論・音声合成は別途検査）')==true;}catch(_){return false;}
}

const aivisBertInferenceEnvironment='aivis.mobile.bert.inference';
bool get bundledAivisBertInferenceAvailable {
 if(!bundledAivisFrontendAvailable)return false;
 try{final path=platform.bundledAivisOrtPath().toNativeUtf8();try{final lib=platform.openBundledVoice();lib.lookup<NativeFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_BertPart301>,Int32)>>('avs_aivis_bert301_batch');return lib.lookupFunction<Int32 Function(Pointer<Utf8>),int Function(Pointer<Utf8>)>('avs_aivis_bert278_abi')(path)==278;}finally{malloc.free(path);}}catch(_){return false;}
}
Future<bool> _bertDataPresent()async{
 try{final root=await _root(),recorded=await _tokenizerHash(root);return recorded!=null&&await _valid(File('${root.path}/tokenizer.json'),recorded,1024*1024)&&await _valid(File('${root.path}/model.onnx'),_bertHash,_bertMax);}catch(_){return false;}
}
final class _BertPart301 extends Struct {
 external Pointer<Int64> ids;
 external Pointer<Int32> repeats;
 @Int32() external int n;
 @Int32() external int phones;
 external Pointer<Float> out;
 @UintPtr() external int capacity;
 @UintPtr() external int written;
}
List<Float32List> _executeBertBatch301(String model,List<Map<String,dynamic>> tokens){
 if(tokens.isEmpty||tokens.length>4)throw const FormatException('BERTバッチ範囲');
 final library=platform.openBundledVoice();
 final old=library.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_BertPart301>,Int32),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_BertPart301>,int)>('avs_aivis_bert301_batch');
 final run=library.providesSymbol('avs_aivis_bert768_batch')?library.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_BertPart301>,Int32,Int32,Pointer<Int32>),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_BertPart301>,int,int,Pointer<Int32>)>('avs_aivis_bert768_batch'):null;
 final arena=Arena();
 try{
  final runtime=platform.bundledAivisOrtPath().toNativeUtf8(allocator:arena),path=model.toNativeUtf8(allocator:arena),parts=arena<_BertPart301>(tokens.length);
  for(var i=0;i<tokens.length;i++){
   final ids=List<int>.from(tokens[i]['input_ids'] as List),repeats=List<int>.from(tokens[i]['repeats'] as List),phones=tokens[i]['phone_count'] as int;
   if(ids.length<3||ids.length>202||repeats.length!=ids.length||phones<3||phones>256)throw const FormatException('BERT入力範囲');
   final p=parts[i];p.n=ids.length;p.phones=phones;p.ids=arena<Int64>(ids.length);p.repeats=arena<Int32>(ids.length);p.capacity=1024*phones;p.out=arena<Float>(p.capacity);p.written=0;
   p.ids.asTypedList(ids.length).setAll(0,ids);p.repeats.asTypedList(ids.length).setAll(0,repeats);
  }
  final used=arena<Int32>();
  final rc=run!=null?run(runtime,path,parts,tokens.length,1,used):old(runtime,path,parts,tokens.length);
  if(rc==0&&run!=null&&(used.value<0||used.value>2))throw StateError('Aivis BERT provider metadata invalid');if(rc==-7)throw StateError('BERTモデルファイル不正');if(rc!=0)throw StateError('BERT ONNXバッチ実行失敗 $rc');
  final result=<Float32List>[];for(var i=0;i<tokens.length;i++){final p=parts[i];if(p.written!=p.capacity)throw StateError('BERT特徴量容量不正');result.add(Float32List.fromList(p.out.asTypedList(p.written)));}return result;
 }finally{arena.releaseAll();}
}
// Foundation BERT tensor/feature contract, extended to a bounded session.
Future<List<Float32List>> runBundledAivisBertBatch301(List<Map<String,dynamic>> plans,BundledVoiceCancel cancel)async{
 cancel.check();if(plans.isEmpty||plans.length>4||!bundledAivisBertInferenceAvailable)throw StateError('設定でBERTデータ・ONNX環境を検査してください');
 final root=await _root(),tokenizer=File('${root.path}/tokenizer.json'),model=File('${root.path}/model.onnx'),tokenHash=await _tokenizerHash(root);
 if(tokenHash==null||!await _valid(tokenizer,tokenHash,1024*1024))throw StateError('BERT語彙改変');
 final tokens=<Map<String,dynamic>>[];for(final plan in plans){cancel.check();tokens.add(await prepareBundledAivisBertTokens(tokenizer,plan));}
 if(!await _valid(tokenizer,tokenHash,1024*1024)||!await _valid(model,_bertHash,_bertMax))throw StateError('BERTモデル・語彙改変');
 cancel.check();final modelPath=model.path;final features=await inferenceMemory.run(MemoryNeed('BERT特徴量バッチ',inferencePeak(InferenceWork.bert,await model.length())+32*memoryMiB),()=>Isolate.run(()=>_executeBertBatch301(modelPath,tokens)),check:cancel.check);cancel.check();
 if(!await _valid(model,_bertHash,_bertMax)||!await _valid(tokenizer,tokenHash,1024*1024)||await _tokenizerHash(root)!=tokenHash)throw StateError('BERTモデル・語彙改変');cancel.check();
 if(features.length!=plans.length)throw StateError('BERTバッチ件数不正');
 for(var i=0;i<features.length;i++){final f=features[i];if(f.length!=1024*(tokens[i]['phone_count'] as int)||f.any((v)=>!v.isFinite||v.abs()>1000)||f.every((v)=>v==0))throw StateError('BERT特徴量不正');}return features;
}
Future<Float32List> runBundledAivisBertFeatures(Map<String,dynamic> plan,BundledVoiceCancel cancel)async=>(await runBundledAivisBertBatch301([plan],cancel)).single;
Future<bool> setupBundledAivisBertInference(BuildContext context)async{
 if(!bundledAivisBertInferenceAvailable)return false;
 if(!await bundledVoicePresent()){if(!context.mounted||!await setupBundledVoice(context))return false;}
 if(!await _bertDataPresent()){if(!context.mounted||!await setupBundledAivisBert(context))return false;}
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(aivisBertInferenceEnvironment,(report)async{
  final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisBertInferenceEnvironment,cancel.stop);
  try{report('実Open JTalk解析・BERT入力作成');final plans=await prepareBundledAivisPlans('あ。',true,cancel);if(plans.length!=1)throw StateError('BERT検査発話不正');report('BERT ONNX CPU推論（中断は現在の推論終了後）');final features=await runBundledAivisBertFeatures(plans.single,cancel);if(features.every((v)=>v==0))throw StateError('BERT特徴量が全てゼロ');cancel.check();return true;}
  catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisBertInferenceEnvironment,null);}
 },readyMessage:'BERT ONNX・音素対応特徴量検査成功（音響合成は別途検査）')==true;}catch(_){return false;}
}

const aivisModelMetadataEnvironment='aivis.mobile.model.metadata';
Future<String?> _importBundledAivisModelHash820(BuildContext context,{bool continueToSynthesis=false})async{
 if(!bundledAivisFrontendAvailable)return null;
 try{return await environmentTasks.run<String>(aivisModelMetadataEnvironment,(report)async{
  final picked=await openFile();if(picked==null||!context.mounted)return null;
  if(!picked.name.toLowerCase().endsWith('.aivmx'))throw const FormatException('AIVMX (.aivmx) を選択してください');
  final size=await picked.length();if(size<32)throw const FormatException('AIVMX形式不正');
  final root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/aivis-models/metadata278');await root.create(recursive:true);
  final stage=await root.createTemp('.staging-'),cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisModelMetadataEnvironment,cancel.stop);
  try{final model=File('${stage.path}/model.aivmx'),writer=await model.open(mode:FileMode.write);var count=0,last=-1;
   try{await for(final block in picked.openRead()){cancel.check();count+=block.length;if(count>size)throw StateError('モデル容量変更');await writer.writeFrom(block);final pct=count*100~/size;if(pct!=last){last=pct;report('AIVMXコピー $pct%');}}await writer.flush();}finally{await writer.close();}
   if(count!=size)throw StateError('AIVMXコピー不完全');cancel.check();report('AIVMXメタデータ・スタイルベクトル検査（推論なし）');
   final meta=await runBundledAivisFrontend({'op':'inspect_aivmx','path':model.path});cancel.check();final hash=meta['sha256'] as String;
   if(meta['metadata_only']!=true||meta['bytes']!=size||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)||!await _valid(model,hash,null))throw StateError('AIVMX照合失敗');
   if(!context.mounted)return null;
   final approved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:Text('AIVMX: ${meta['name']}'),content:SingleChildScrollView(child:Text(avsFormat822(context,'format.90d20466f917cd4f',{'v1': (meta['sample_rate']).toString(), 'v2': (hash).toString(), 'v3': (meta['license']==''?avsMessage822(context,'gui.a5a1c88922c3fd62'):meta['license']).toString()}) +(continueToSynthesis?aivisDependencies825:avsMessage822(context,'gui.92fd5c851beb9eee'))+'')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(continueToSynthesis?avsMessage822(context,'gui.fe03fe2ae1edccae'):avsMessage822(context,'gui.75fac17cb4d285f0')))]));
   if(approved!=true||cancel.cancelled)return null;final dest=Directory('${root.path}/$hash');final type=await FileSystemEntity.type(dest.path,followLinks:false);
   if(type==FileSystemEntityType.directory){if(!await _valid(File('${dest.path}/model.aivmx'),hash,null))throw StateError('既存AIVMXが改変されています');final receipt=File('${dest.path}/metadata.json');if(await FileSystemEntity.type(receipt.path,followLinks:false)!=FileSystemEntityType.file||await receipt.length()>100000||await receipt.readAsString()!=jsonEncode(meta))throw StateError('既存AIVMX記録不一致');return hash;}
   if(type!=FileSystemEntityType.notFound)throw StateError('AIVMX保存先不正');
   final peers=await _aivisModels(ready:false);cancel.check();
   final speakerId=int.parse(hash.substring(0,8),radix:16);
   if(peers.length>=32||peers.any((m)=>m['id']==speakerId))throw StateError('AIVMX話者ID衝突または管理上限32音源');
   await File('${stage.path}/metadata.json').writeAsString(jsonEncode(meta),flush:true);cancel.check();environmentTasks.setCancellation(aivisModelMetadataEnvironment,null);await stage.rename(dest.path);return hash;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisModelMetadataEnvironment,null);if(await stage.exists())await stage.delete(recursive:true);}
 },readyMessage:'AIVMXメタデータ・スタイル検査／保存成功（推論・話者登録未接続）');}catch(_){return null;}
}

Future<bool> importBundledAivisModelMetadata(BuildContext context)async=>
 (await _importBundledAivisModelHash820(context))!=null;

// RenderPrepared442: only imported, approved and inference-tested local AIVMX.
const aivisAcousticEnvironment='aivis.mobile.acoustic';
bool get bundledAivisAcousticAvailable {
 if(!bundledAivisBertInferenceAvailable)return false;
 try{return platform.openBundledVoice().lookupFunction<Int32 Function(),int Function()>('avs_aivis279_abi')()==279&&platform.openBundledVoice().lookup<NativeFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_AcousticPart300>,Int32,Pointer<Float>,Int32,Float,Float)>>('avs_aivis300_batch').address!=0;}catch(_){return false;}
}
Future<Directory> _modelsRoot()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/aivis-models/metadata278');
Future<List<Map<String,dynamic>>> _aivisModels({required bool ready})async{
 final root=await _modelsRoot(),rows=<Map<String,dynamic>>[];if(!await root.exists())return rows;
 await for(final entry in root.list(followLinks:false)){
  if(entry is! Directory)continue;final hash=entry.uri.pathSegments.where((s)=>s.isNotEmpty).last;if(!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash))continue;
  final record=File('${entry.path}/metadata.json'),model=File('${entry.path}/model.aivmx'),marker=File('${entry.path}/acoustic279.ready');
  try{
   if(ready&&(await FileSystemEntity.type(marker.path,followLinks:false)!=FileSystemEntityType.file||await marker.length()!=64||await marker.readAsString()!=hash))continue;
   if(await FileSystemEntity.type(record.path,followLinks:false)!=FileSystemEntityType.file||await record.length()>100000||!await _valid(model,hash,null))continue;
   final meta=await runBundledAivisFrontend({'op':'inspect_aivmx','path':model.path});
   if(meta['sha256']!=hash||await record.readAsString()!=jsonEncode(meta))continue;
   rows.add({...meta,'path':model.path,'id':int.parse(hash.substring(0,8),radix:16)});if(rows.length>32)throw StateError('AIVMX管理上限32音源');
  }catch(e){if(rows.length>32)rethrow;continue;}
 }
 final ids=<int>{};for(final row in rows){if(!ids.add(row['id'] as int))throw StateError('AIVMX話者ID衝突');}rows.sort((a,b)=>(a['sha256'] as String).compareTo(b['sha256'] as String));return rows;
}
Future<bool> bundledAivisAcousticPresent()async{try{return bundledAivisAcousticAvailable&&await bundledVoicePresent()&&await _bertDataPresent()&&(await _aivisModels(ready:true)).isNotEmpty;}catch(_){return false;}}
final class _AcousticPart300 extends Struct {
 external Pointer<Int64> phones;
 external Pointer<Int64> tones;
 external Pointer<Int64> language;
 @Int32() external int n;
 external Pointer<Float> bert;
 external Pointer<Uint8> out;
 @UintPtr() external int cap;
 @UintPtr() external int written;
}
List<Uint8List> _acousticBatchNative(String model,List<Map<String,dynamic>> plans,List<Float32List> features,List<double> style,int rate,double speed,double volume){
 if(plans.isEmpty||plans.length>4||features.length!=plans.length||style.length!=256||rate<16000||rate>48000)throw const FormatException('AIVMXバッチ形状不正');
 final run=platform.openBundledVoice().lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_AcousticPart300>,Int32,Pointer<Float>,Int32,Float,Float),int Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<_AcousticPart300>,int,Pointer<Float>,int,double,double)>('avs_aivis300_batch');
 final arena=Arena();
 try{
  final runtime=platform.bundledAivisOrtPath().toNativeUtf8(allocator:arena),path=model.toNativeUtf8(allocator:arena),parts=arena<_AcousticPart300>(plans.length),s=arena<Float>(256);s.asTypedList(256).setAll(0,style);
  for(var i=0;i<plans.length;i++){
   final plan=plans[i],phones=List<int>.from(plan['phones'] as List),tones=List<int>.from(plan['tones'] as List),language=List<int>.from(plan['language'] as List),bert=features[i],n=phones.length;
   if(n<3||n>256||tones.length!=n||language.length!=n||bert.length!=1024*n)throw const FormatException('AIVMX入力形状不正');
   final p=parts[i];p.n=n;p.phones=arena<Int64>(n);p.tones=arena<Int64>(n);p.language=arena<Int64>(n);p.bert=arena<Float>(bert.length);p.cap=44+rate*120;p.out=arena<Uint8>(p.cap);p.written=0;
   p.phones.asTypedList(n).setAll(0,phones);p.tones.asTypedList(n).setAll(0,tones);p.language.asTypedList(n).setAll(0,language);p.bert.asTypedList(bert.length).setAll(0,bert);
  }
  final rc=run(runtime,path,parts,plans.length,s,rate,speed,volume);if(rc!=0)throw StateError('AIVMX音響バッチ推論失敗 $rc');
  final result=<Uint8List>[];for(var i=0;i<plans.length;i++){final p=parts[i];if(p.written<46||p.written>p.cap)throw StateError('AIVMX WAV出力容量不正');result.add(Uint8List.fromList(p.out.asTypedList(p.written)));}return result;
 }finally{arena.releaseAll();}
}
bool _acousticBusy=false;
Uint8List _acousticWave300(Uint8List data,int rate){
 final wav=Uint8List(44+data.length),h=ByteData.sublistView(wav);wav.setAll(0,ascii.encode('RIFF'));h.setUint32(4,wav.length-8,Endian.little);wav.setAll(8,ascii.encode('WAVEfmt '));h.setUint32(16,16,Endian.little);h.setUint16(20,1,Endian.little);h.setUint16(22,1,Endian.little);h.setUint32(24,rate,Endian.little);h.setUint32(28,rate*2,Endian.little);h.setUint16(32,2,Endian.little);h.setUint16(34,16,Endian.little);wav.setAll(36,ascii.encode('data'));h.setUint32(40,data.length,Endian.little);wav.setAll(44,data);return wav;
}
// Foundation RenderBatch442Async: prepare a bounded group, release BERT,
// then load the acoustic model once for the group. No resident session.
Future<List<Uint8List>> _renderAcousticGroup300(Map<String,dynamic> model,List<String> texts,double speed,double volume,BundledVoiceCancel cancel)async{
 if(_acousticBusy)throw StateError('AIVMX別ジョブ実行中');_acousticBusy=true;
 try{
  if(texts.isEmpty||texts.length>4||texts.any((text)=>text.trim().isEmpty||text.runes.length>200)||!speed.isFinite||speed<.5||speed>2||!volume.isFinite||volume<0||volume>2)throw const FormatException('AIVMX 発話数・文字数・速度／音量範囲');
  final path=model['path'] as String,rate=model['sample_rate'] as int,hash=model['sha256'] as String;
  if(!await _valid(File(path),hash,null))throw StateError('AIVMX改変');
  final all=<(int,Map<String,dynamic>)>[];
  for(var i=0;i<texts.length;i++){
   cancel.check();final plans=await prepareBundledAivisPlans(texts[i],model['add_blank'] as bool,cancel);if(plans.isEmpty||plans.length>32)throw StateError('AIVMX発話分割上限');
   for(final plan in plans){all.add((i,plan));}
  }
  final samples=List.generate(texts.length,(_)=>BytesBuilder(copy:false));final limit=rate*120,style=(model['style'] as List).map((v)=>(v as num).toDouble()).toList();
  for(var start=0;start<all.length;){
   cancel.check();final end=(start+4).clamp(0,all.length).toInt(),group=all.sublist(start,end),plans=group.map((p)=>p.$2).toList();
   final features=await runBundledAivisBertBatch301(plans,cancel);
   if(!await _valid(File(path),hash,null))throw StateError('AIVMX改変');cancel.check();
   final waves=await inferenceMemory.run(MemoryNeed('AIVMX音響バッチ',inferencePeak(InferenceWork.speech,await File(path).length())+64*memoryMiB),()=>Isolate.run(()=>_acousticBatchNative(path,plans,features,style,rate,speed,volume)),check:cancel.check);cancel.check();
   if(!await _valid(File(path),hash,null))throw StateError('AIVMX改変');cancel.check();
   for(var j=0;j<group.length;j++){
    final wav=waves[j],plan=group[j].$2,pcm=samples[group[j].$1],h=ByteData.sublistView(wav);
    if(wav.length<46||ascii.decode(wav.sublist(0,4))!='RIFF'||ascii.decode(wav.sublist(8,16))!='WAVEfmt '||ascii.decode(wav.sublist(36,40))!='data'||h.getUint32(4,Endian.little)!=wav.length-8||h.getUint32(16,Endian.little)!=16||h.getUint16(20,Endian.little)!=1||h.getUint16(22,Endian.little)!=1||h.getUint32(24,Endian.little)!=rate||h.getUint16(34,Endian.little)!=16||h.getUint32(40,Endian.little)!=wav.length-44||(wav.length-44).isOdd)throw StateError('AIVMX WAV形式不正');
    final pause=plan['pause_ms'];if(pause is! int||pause<0||pause>5000)throw StateError('AIVMX発話間隔不正');final silence=(rate*pause~/1000)*2;
    if(pcm.length+wav.length-44+silence>limit)throw StateError('AIVMX合計音声長60秒上限');pcm.add(Uint8List.sublistView(wav,44));if(silence>0)pcm.add(Uint8List(silence));
   }start=end;
  }
  cancel.check();return [for(final pcm in samples)_acousticWave300(pcm.takeBytes(),rate)];
 }finally{_acousticBusy=false;}
}
Future<Uint8List> _renderAcoustic(Map<String,dynamic> model,String text,double speed,double volume,BundledVoiceCancel cancel)async=>(await _renderAcousticGroup300(model,[text],speed,volume,cancel)).single;
/// Keep the selected model through first-run provision and the required PCM test.
Future<bool> admitSelectedAivis820({
 required Future<String?> Function() selectHash,
 required Future<bool> Function() prepare,
 required Future<bool> Function(String) verify,
})async{
 final hash=await selectHash();if(hash==null||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash))return false;
 if(!await prepare())return false;
 return verify(hash);
}
const aivisDependencies825='初回は不足している日本語解析用のVOICEVOX公式辞書・音源と日本語DeBERTa ONNX（約1.3 GB）を取得し、準備完了後にこの音源の合成検査を自動で続けます。モデルは端末内で実行します。\nVOICEVOX: https://voicevox.hiroshiba.jp/term/\nBERT: https://huggingface.co/tsukumijima/deberta-v2-large-japanese-char-wwm-onnx';
Future<bool> _prepareAivisAcoustic820(BuildContext context,{bool approvedWithAivisModel=false})async{
 if(!context.mounted)return false;
 if(!await bundledVoicePresent()&&(!context.mounted||!await setupBundledVoice(context,approvedWithAivisModel:approvedWithAivisModel)))return false;
 if(!await _bertDataPresent()&&(!context.mounted||!await setupBundledAivisBert(context,approvedWithAivisModel:approvedWithAivisModel)))return false;
 return context.mounted;
}
Future<bool> _verifyAivisModel820(BuildContext context,String hash)async{
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(aivisAcousticEnvironment,(report)async{
  final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisAcousticEnvironment,cancel.stop);
  try{
   final models=(await _aivisModels(ready:false)).where((m)=>m['sha256']==hash);cancel.check();
   if(models.length!=1)throw StateError('選択したAIVMXを再検証できません');
   final selected=models.single;environmentTasks.setTarget(aivisAcousticEnvironment,selected['name'] as String);
   await _trialAivis(selected,cancel,report);
   await _markAivis(File(selected['path'] as String).parent,hash,cancel,aivisAcousticEnvironment);return true;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisAcousticEnvironment,null);}
 },readyMessage:'AIVMX短文合成検査成功・話者登録')==true;}catch(_){return false;}
}
Future<bool> addLocalAivis820(BuildContext context)async{
 if(!bundledAivisAcousticAvailable||environmentTasks.active!=null)return false;
 return admitSelectedAivis820(selectHash:()=>_importBundledAivisModelHash820(context,continueToSynthesis:true),
  prepare:() => _prepareAivisAcoustic820(context,approvedWithAivisModel:true),verify:(hash)=>_verifyAivisModel820(context,hash));
}
bool get localAivisAvailable823=>bundledAivisAcousticAvailable||platform.environmentLlamaRid!=null;
Future<bool> addLocalAivis823(BuildContext context)async{
 if(!localAivisAvailable823||environmentTasks.active!=null)return false;
 if(bundledAivisAcousticAvailable)return addLocalAivis820(context);
 final picked=await openFile();if(!context.mounted||picked==null)return false;
 if(!picked.name.toLowerCase().endsWith('.aivmx')){
  ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.91806736842c5555'))));return false;
 }
 // Read the original's real metadata before asking to install any dependency.
 // Unknown versions keep the earlier admitted engine path; no model is executed here.
 AivmxInfo826? info;
 try{info=await inspectAivmx826(File(picked.path));}catch(_){/* legacy engine is authoritative for unknown metadata */}
 if(!context.mounted)return false;
 final details=info==null?'音源情報を事前確認できませんでした。配布元の利用条件を確認してください。':
    '音源: '+info.name+'\n形式: '+info.architecture+'\n利用条件: '+
    (info.license.trim().isEmpty?'記載なし（配布元を確認）':info.license)+'\nSHA-256: '+info.digest;
 final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
  title: Text(avsMessage822(context,'gui.6891707f3f2b151e')),content:SingleChildScrollView(child:SelectableText(picked.name+'\n'+details+avsMessage822(context,'gui.7b528950455a5181'))),
  actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.fe03fe2ae1edccae')))]));
 if(ok!=true||!context.mounted)return false;
 if(!await aivisInstallPresent()&&(!context.mounted||!await setupAivisRuntime(context)))return false;
 if(!context.mounted)return false;
 const task='aivis.desktop.local';
 try{return await environmentTasks.run<bool>(task,(report)async{
  final engine=InstalledAivis();environmentTasks.setCancellation(task,engine.cancel);
  try{await engine.execute('local_install823',localAivis823:picked,report823:report);return true;}finally{await engine.close();}
 },readyMessage:'AIVMX短文合成検査成功・話者登録')==true;}
 catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('AIVMX: '+e.toString().split('\n').lastWhere((line)=>line.trim().isNotEmpty,orElse:()=>e.toString()))));return false;}
}
Future<bool> setupBundledAivisAcoustic(BuildContext context)async{
 if(!bundledAivisAcousticAvailable||environmentTasks.active!=null)return false;
 try{
  final models=await _aivisModels(ready:false);
  if(!context.mounted)return false;
  final selected=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
    title: Text(avsMessage822(context,'gui.bf5bdb88671f9079')),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(avsMessage822(context,'gui.2e49f22cfb7f7354')),
     for(final m in models)ListTile(title:Text(m['name'] as String),subtitle:Text((m['sha256'] as String).substring(0,12)),onTap:()=>Navigator.pop(c,m['sha256'] as String)),
    ])),actions:[
     TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
     TextButton(onPressed:()=>Navigator.pop(c,'file'),child: Text(avsMessage822(context,'gui.3cdd8eaf7b63d9fc'))),
     FilledButton(onPressed:()=>Navigator.pop(c,'hub'),child:const Text('AivisHub')),
    ]));
  if(selected==null||!context.mounted)return false;
  if(selected=='hub')return await setupBundledAivisHub(context);
  if(selected=='file')return await addLocalAivis820(context);
  return await admitSelectedAivis820(selectHash:()async=>selected,
   prepare:()=>_prepareAivisAcoustic820(context),verify:(hash)=>_verifyAivisModel820(context,hash));
 }catch(_){return false;}
}
Future<Uint8List> _renderAivisDialogue796(Map<String,dynamic> model,String text,double speed,double volume,BundledVoiceCancel cancel) async {
  cancel.check();
  final plan=await runBundledAivisFrontend({'op':'jp_long_segments','text':text});
  cancel.check();
  return renderAivisDialogue796(
    plan['parts'],model['sample_rate'] as int,
    (group)=>_renderAcousticGroup300(model,group,speed,volume,cancel),
    cancel.check,_acousticWave300,
  );
}


class BundledAivisClient {
 final cancelToken=BundledVoiceCancel();
 void cancel()=>cancelToken.stop();
 Future<List<Uint8List>> scoreSources(int style,List<String> lyrics)async{
  cancelToken.check();if(lyrics.isEmpty||lyrics.length>4||lyrics.any((x)=>x.runes.length>32)||!bundledAivisAcousticAvailable||!await bundledVoicePresent()||!await _bertDataPresent())throw StateError('AIVMX歌唱環境・歌詞を確認してください');
  final rows=await _aivisModels(ready:true),matches=rows.where((m)=>m['id']==style);cancelToken.check();if(matches.length!=1)throw StateError('AIVMX話者未登録');
  return _renderAcousticGroup300(matches.single,lyrics,1,1,cancelToken);
 }

 Future<Uint8List> execute(String mode,{int? style,String? text,double speed=1,double volume=1})async{
  cancelToken.check();if(!bundledAivisAcousticAvailable||!await bundledVoicePresent()||!await _bertDataPresent())throw StateError('設定でAIVMX音声合成検査を実行してください');final rows=await _aivisModels(ready:true);if(rows.isEmpty)throw StateError('設定でAIVMX音声合成検査を実行してください');cancelToken.check();
  if(mode=='voices')return Uint8List.fromList(utf8.encode(jsonEncode([for(final m in rows){'name':m['name'],'styles':[{'id':m['id'],'name':'標準','type':'talk'}]}])));
  if(mode!='synthesize'||style==null||text==null)throw const FormatException('AIVMX要求不正');final matches=rows.where((m)=>m['id']==style);if(matches.length!=1)throw StateError('AIVMX話者未登録');return _renderAivisDialogue796(matches.single,text,speed,volume,cancelToken);
 }
}


// Foundation StudioNativeAivisCatalog341: download -> metadata -> approved
// real trial -> atomic publication. Never install executable code from the Hub.
const aivisHubEnvironment='aivis.mobile.hub';
bool get aivisHubAvailable591=>bundledAivisAcousticAvailable||platform.environmentLlamaRid!=null;

const _hubApi='api.aivis-project.com';
const _hubHosts={_hubApi,'assets.aivis-project.com'};
Future<void> _trialAivis(Map<String,dynamic> model,BundledVoiceCancel cancel,void Function(String) report)async{
 report('BERT特徴量・AIVMX音響推論検査（中断は現在のONNX実行終了後）');
 final wav=await _renderAcoustic(model,'こんにちは。',1,1,cancel);cancel.check();
 if(!wav.skip(44).any((v)=>v!=0))throw StateError('合成検査が無音');
}
Future<void> _markAivis(Directory dir,String hash,BundledVoiceCancel cancel,String task)async{
 final marker=File('${dir.path}/acoustic279.ready');
 final type=await FileSystemEntity.type(marker.path,followLinks:false);
 if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('AIVMX検査記録保存先不正');
 final pending=File('${marker.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
 try{await pending.writeAsString(hash,flush:true);cancel.check();environmentTasks.setCancellation(task,null);await pending.rename(marker.path);}
 finally{if(await pending.exists())await pending.delete();}
}
Future<HttpClientResponse> _hubResponse(HttpClient client,Uri initial,BundledVoiceCancel cancel,{required bool download})async{
 var uri=initial;
 for(var i=0;i<=5;i++){
  cancel.check();if(uri.scheme!='https'||uri.port!=443||uri.userInfo.isNotEmpty||!_hubHosts.contains(uri.host)||(!download&&uri!=initial))throw StateError('AivisHub配布先未承認。公式サイトからファイルを取得してください');
  final req=await client.getUrl(uri).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');req.headers.set('User-Agent','ArticleVideoStudio/1.0');
  final res=await req.close().timeout(const Duration(seconds:45));
  if([301,302,303,307,308].contains(res.statusCode)){
   final loc=res.headers.value('location');if(!download||i==5||loc==null)throw StateError('AivisHub転送不正');
   // Do not read an unbounded redirect body or forward credentials.
   await res.drain<void>().timeout(const Duration(seconds:5));uri=uri.resolve(loc);continue;
  }
  if(res.statusCode!=200)throw SetupHttpError('AivisHub',res.statusCode);return res;
 }
 throw StateError('AivisHub転送上限');
}
Future<List<Map<String,dynamic>>> _searchAivisHub(String keyword,int page,BundledVoiceCancel cancel,void Function(String) report)=>
 retrySetupTransfer(()=>_searchAivisHubOnce(keyword,page,cancel),check:cancel.check,report:report);
Future<List<Map<String,dynamic>>> _searchAivisHubOnce(String keyword,int page,BundledVoiceCancel cancel)async{
 final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{
  final uri=Uri.https(_hubApi,'/v1/aivm-models/search',{'sort':'download','limit':'24','page':'$page','keyword':keyword});
  final res=await _hubResponse(client,uri,cancel,download:false);const limit=512*1024;
  if(res.contentLength>limit)throw StateError('AivisHub一覧容量上限');final bytes=BytesBuilder(copy:false);
  await for(final block in res.timeout(const Duration(seconds:30))){cancel.check();if(bytes.length+block.length>limit)throw StateError('AivisHub一覧容量上限');bytes.add(block);}
  cancel.check();return parseAivisHub591(utf8.decode(bytes.takeBytes()));
 }finally{cancel.client=null;client.close(force:true);}
}
Future<int> _downloadAivisHub(String id,File model,BundledVoiceCancel cancel,void Function(String) report)=>
 retrySetupTransfer(()=>_downloadAivisHubOnce(id,model,cancel,report),check:cancel.check,report:report);
Future<int> _downloadAivisHubOnce(String id,File model,BundledVoiceCancel cancel,void Function(String) report)async{
 if(!RegExp(r'^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$').hasMatch(id))throw const FormatException('AivisHub UUID不正');
 final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{
  final res=await _hubResponse(client,Uri.https(_hubApi,'/v1/aivm-models/$id/download',{'model_type':'AIVMX'}),cancel,download:true);
  final total=res.contentLength;if(total==0)throw StateError('空のAIVMX');
  final out=await model.open(mode:FileMode.write);var count=0,last=-1;final clock=Stopwatch()..start();
  try{await for(final bytes in res.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if((total>=0&&count>total)||clock.elapsed>const Duration(minutes:45))throw StateError('AIVMX応答長不一致・取得時間上限');await out.writeFrom(bytes);final progress=total>0?count*100~/total:count~/1048576;if(progress!=last){last=progress;report(total>0?'AIVMX取得 $progress% / ${(count/1048576).toStringAsFixed(1)} / ${(total/1048576).toStringAsFixed(1)} MiB':'AIVMX取得 $progress MiB');}}await out.flush();}finally{await out.close();}
  cancel.check();if(total>=0&&count!=total)throw const SetupIncompleteTransfer('AIVMX転送長不一致');if(count<32)throw StateError('AIVMX容量不正');return count;
 }finally{cancel.client=null;client.close(force:true);}
}
/// Browse and approve a catalogue entry without provisioning any synthesis dependencies.
Future<Map<String,dynamic>?> chooseAivisHubModel818(
 BuildContext context,{required bool mobile,required Future<List<Map<String,dynamic>>> Function(String,int) search,
})async{
    var keyword='';var page=1;
    final query=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.53fb4998a72b7931')),content:TextField(maxLength:100,onChanged:(v)=>keyword=v,decoration: InputDecoration(hintText:avsMessage822(context,'gui.da908d1aca5ec116'))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,keyword.trim()),child: Text(avsMessage822(context,'gui.3c2220c03a030f40')))]));
    if(query==null||!context.mounted)return null;Map<String,dynamic>? chosen;
    while(chosen==null){
     final rows=await search(query,page);if(!context.mounted)return null;
     final selected=await showDialog<Object>(context:context,builder:(c)=>AlertDialog(title:Text(avsFormat822(context,'format.71d0105906761900',{'v1': (page).toString()})),content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[if(rows.isEmpty) Text(avsMessage822(context,'gui.673dc4ec4ebc3beb')),for(final row in rows)ListTile(title:Text(row['name'] as String),subtitle:Text('${row['license']}\n${row['description']}',maxLines:4,overflow:TextOverflow.ellipsis),onTap:()=>Navigator.pop(c,row))]))),actions:[TextButton(onPressed:page>1?()=>Navigator.pop(c,-1):null,child: Text(avsMessage822(context,'gui.66473c1f68e166cb'))),TextButton(onPressed:rows.length>=24?()=>Navigator.pop(c,1):null,child: Text(avsMessage822(context,'gui.f0222d825a3cfe91'))),TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
     if(selected==null||!context.mounted)return null;if(selected is int){page+=selected;continue;}chosen=selected as Map<String,dynamic>;
    }
    final entry=chosen,id=entry['id'] as String,source='https://hub.aivis-project.com/aivm-models/$id';
    final download=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(avsFormat822(context,'format.79cb161d0ba036c3',{'v1': (entry['name']).toString()})),content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.882094a0098543df',{'v1': (source).toString(), 'v2': (entry['license']).toString()}) +(mobile?'\n'+aivisDependencies825:'')+'${mobile?'':avsMessage822(context,'gui.c918c1c4387867a9')}')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.98c5ce89799b6aa0')))]));
    return download==true&&context.mounted?entry:null;
}
Future<bool> setupBundledAivisHub(BuildContext context)async{
 if(!aivisHubAvailable591||environmentTasks.active!=null)return false;
 final mobile=bundledAivisAcousticAvailable;
 try{
  final entry=await environmentTasks.run<Map<String,dynamic>>(aivisHubEnvironment,(report)async{
   final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisHubEnvironment,cancel.stop);
   try{return await chooseAivisHubModel818(context,mobile:mobile,search:(query,page){
    report('AivisHub公開音源 $page ページを取得');return _searchAivisHub(query,page,cancel,report);
   });}catch(_){if(cancel.cancelled)return null;rethrow;}
  },readyMessage:'AivisHub音源の利用条件を確認');
  if(entry==null||!context.mounted)return false;
  if(!mobile){if(!await aivisInstallPresent()&&(!context.mounted||!await setupAivisRuntime(context)))return false;}
  if(mobile&&!await _prepareAivisAcoustic820(context,approvedWithAivisModel:true))return false;
  if(!context.mounted)return false;
  final id=entry['id'] as String,source='https://hub.aivis-project.com/aivm-models/$id';
  return await environmentTasks.run<bool>(aivisHubEnvironment,(report)async{
   final cancel=BundledVoiceCancel();environmentTasks.setCancellation(aivisHubEnvironment,cancel.stop);Directory? staging;
   try{
    cancel.check();
    if(!mobile){
     final engine=InstalledAivis();environmentTasks.setCancellation(aivisHubEnvironment,engine.cancel);
     try{report('AivisSpeech公式APIでモデル導入・実合成検査');await engine.execute('hub_install',hubUuid:id);cancel.check();final receipts=Directory('${(await aivisRuntimeRoot()).path}/hub591');await receipts.create(recursive:true);await File('${receipts.path}/$id.json').writeAsString(jsonEncode({'id':id,'source':source,'name':entry['name'],'license':entry['license'],'trial':true}),flush:true);return true;}
     finally{await engine.close();}
    }
    final root=await _modelsRoot();await root.create(recursive:true);final stage=await root.createTemp('.hub-staging-');staging=stage;final model=File('${stage.path}/model.aivmx');
    environmentTasks.setTarget(aivisHubEnvironment,entry['name'] as String);
    final size=await _downloadAivisHub(id,model,cancel,report);report('AIVMX形式・SHA-256・利用条件検査');
    final meta=await runBundledAivisFrontend({'op':'inspect_aivmx','path':model.path});cancel.check();final hash=meta['sha256'] as String;
    if(meta['metadata_only']!=true||meta['bytes']!=size||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)||!await _valid(model,hash,null))throw StateError('AIVMX照合失敗');
    if(!context.mounted)return null;final approve=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(avsFormat822(context,'format.5ffc5d50427e1b8a',{'v1': (meta['name']).toString()})),content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.3f2d4c6e944533b7',{'v1': (source).toString(), 'v2': (meta['license']==''?avsMessage822(context,'gui.a5a1c88922c3fd62'):meta['license']).toString(), 'v3': (hash).toString(), 'v4': (meta['sample_rate']).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.fe03fe2ae1edccae')))]));
    if(approve!=true)return null;cancel.check();
    final existing=await _aivisModels(ready:false),speakerId=int.parse(hash.substring(0,8),radix:16);
    if(existing.any((m)=>m['id']==speakerId&&m['sha256']!=hash)||(!existing.any((m)=>m['sha256']==hash)&&existing.length>=32))throw StateError('AIVMX話者ID衝突または管理上限32音源');
    final dest=Directory('${root.path}/$hash'),type=await FileSystemEntity.type(dest.path,followLinks:false);
    if(type==FileSystemEntityType.directory){
     final match=existing.where((m)=>m['sha256']==hash);if(match.length!=1)throw StateError('既存AIVMX記録不一致');
     await _trialAivis(match.single,cancel,report);await _markAivis(dest,hash,cancel,aivisHubEnvironment);return true;
    }
    if(type!=FileSystemEntityType.notFound)throw StateError('AIVMX保存先不正');
    await _trialAivis({...meta,'path':model.path,'id':speakerId},cancel,report);
    await File('${stage.path}/metadata.json').writeAsString(jsonEncode(meta),flush:true);
    await File('${stage.path}/hub280.json').writeAsString(jsonEncode({'id':id,'source':source,'sha256':hash,'bytes':size,'license':meta['license']}),flush:true);
    await File('${stage.path}/acoustic279.ready').writeAsString(hash,flush:true);cancel.check();environmentTasks.setCancellation(aivisHubEnvironment,null);
    await stage.rename(dest.path);return true;
   }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(aivisHubEnvironment,null);if(staging!=null&&await staging.exists())await staging.delete(recursive:true);}
  },readyMessage:'AivisHub AIVMX合成検査成功・話者登録')==true;
 }catch(_){return false;}
}

bool get aivisDesktopHubManager593=>!bundledAivisAcousticAvailable&&platform.environmentLlamaRid!=null;
/// Restore/recheck an explicitly chosen Hub receipt through the same owned
/// engine path. Never delete a model referenced by another project.
Future<bool> manageAivisHub593(BuildContext context)async{
 if(!aivisDesktopHubManager593||environmentTasks.active!=null)return false;
 try{
  final root=Directory('${(await aivisRuntimeRoot()).path}/hub591'),rows=<Map<String,dynamic>>[];
  if(await root.exists()){await for(final entry in root.list(followLinks:false)){if(entry is! File||await entry.length()>65536)continue;try{final row=aivisHubReceipt593(entry.path.split(Platform.pathSeparator).last,await entry.readAsString());if(row!=null)rows.add(row);}catch(_){/* Ignore corrupt receipt. */}}}
  rows.sort((a,b)=>(a['name'] as String).compareTo(b['name'] as String));if(!context.mounted)return false;
  final id=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.d3b3bcbfd83c156e')),content:SizedBox(width:460,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.1c069a8c2e72eaf9')),if(rows.isEmpty) Text(avsMessage822(context,'gui.17fd7d782dd115c5')),for(final row in rows)ListTile(title:Text(row['name'] as String),subtitle:Text('${row['license']}\n${row['source']}',maxLines:3,overflow:TextOverflow.ellipsis),trailing:const Icon(Icons.refresh),onTap:()=>Navigator.pop(c,row['id'] as String))]))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
  if(id==null||!context.mounted)return false;
  if(!await aivisInstallPresent()&&(!context.mounted||!await setupAivisRuntime(context)))return false;
  return await environmentTasks.run<bool>(aivisHubEnvironment,(report)async{final engine=InstalledAivis();environmentTasks.setCancellation(aivisHubEnvironment,engine.cancel);try{report('導入済みAivisHub音源の実合成を再検査・不足時再取得');await engine.execute('hub_install',hubUuid:id);return true;}finally{await engine.close();}},readyMessage:'AivisHub音源再検査成功')==true;
 }catch(e){if(context.mounted)await showDialog<void>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.e1faa9441d1a4390')),content:Text(e.toString(),maxLines:8,overflow:TextOverflow.ellipsis),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));return false;}
}
