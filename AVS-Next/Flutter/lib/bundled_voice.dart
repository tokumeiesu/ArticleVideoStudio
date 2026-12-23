import 'avs_language822.dart';
import 'environment_transfer_recovery.dart';
import 'inference_memory.dart';
import 'voice_score295.dart';
// Android E10d / Apple342 / R141ifix14a: app-bundled CORE and dictionary, fixed VVM data only.
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'environment_tasks.dart';
import 'voice_pack_pins433.dart';
import 'platform/native_library.dart' as platform;

const _sha='917e592cae92a02fb7668bd9e168df4e39c8ab2f5302c2be71906c70ec4e2df2';
const _url='https://github.com/VOICEVOX/voicevox_vvm/releases/download/0.16.4/0.vvm';
const _limit=512*1024*1024;
const _hosts={'github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'};
const bundledVoiceEnvironment='voicevox';
bool _busy=false;
bool get bundledVoiceAvailable {try{return platform.openBundledVoice().lookupFunction<Int32 Function(),int Function()>('avs_voice275_abi')()==275;}catch(_){return false;}}
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/voicevox/bundled275');
File _model(Directory root)=>File('${root.path}/$_sha.vvm');
Future<bool> _valid(File f)async=>await FileSystemEntity.type(f.path,followLinks:false)==FileSystemEntityType.file&&await f.length()>0&&await f.length()<=_limit&&(await sha256.bind(f.openRead()).first).toString()==_sha;
Future<bool> bundledVoicePresent()async{try{final root=await _root();final receipt=File('${root.path}/ready.txt');return await receipt.exists()&&await receipt.length()==64&&await receipt.readAsString()==_sha&&await _valid(_model(root));}catch(_){return false;}}
class BundledVoiceCancel {
 bool cancelled=false;HttpClient? client;
 void stop(){cancelled=true;client?.close(force:true);}
 void check(){if(cancelled)throw StateError('音声処理を中断しました');}
}
Future<File> _fetch(Directory root,BundledVoiceCancel cancel,void Function(String) report,{int pack=0})=>
 retrySetupTransfer(()=>_fetchOnce(root,cancel,report,pack),check:cancel.check,report:report);
Future<File> _fetchOnce(Directory root,BundledVoiceCancel cancel,void Function(String) report,int pack)async{
 final pin=voicePackPins433[pack]!;final limit=pack==0?_limit:0x7fffffffffffffff;
 Future<bool> valid(File f)async=>await FileSystemEntity.type(f.path,followLinks:false)==FileSystemEntityType.file&&await f.length()>0&&await f.length()<=limit&&(await sha256.bind(f.openRead()).first).toString()==pin;
 cancel.check();final target=File('${root.path}/$pin.vvm');if(await valid(target))return target;
 if(await FileSystemEntity.type(target.path,followLinks:false)==FileSystemEntityType.link)throw StateError('不正なモデルリンク');
 final part=File('${target.path}.part');final type=await FileSystemEntity.type(part.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('不正な途中ファイル');
 if(await valid(part)){cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);}
 var offset=await part.exists()?await part.length():0;if(offset>=limit){await part.delete();offset=0;}
 final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
 try{
  final initial=Uri.parse(_url.replaceFirst('/0.vvm','/$pack.vvm'));var uri=initial;HttpClientResponse? response;
  for(var i=0;i<=6;i++){
   cancel.check();if(uri.scheme!='https'||!_hosts.contains(uri.host)||uri.port!=443||uri.userInfo.isNotEmpty||(uri.host==initial.host&&uri.path!=initial.path))throw StateError('VVM配布先不正');
   final req=await client.getUrl(uri).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');if(offset>0)req.headers.set('Range','bytes=$offset-');
   final r=await req.close().timeout(const Duration(seconds:30));if([301,302,303,307,308].contains(r.statusCode)){final location=r.headers.value('location');if(location==null||i==6)throw StateError('VVM転送不正');await r.drain<void>().timeout(const Duration(seconds:10));uri=uri.resolve(location);continue;}response=r;break;
  }
  final r=response;if(r==null)throw StateError('VVM応答なし');int total;
  if(r.statusCode==206){final m=RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(r.headers.value('content-range')??'');if(m==null||int.parse(m[1]!)!=offset||int.parse(m[2]!)+1!=int.parse(m[3]!))throw StateError('VVM再開位置不一致');total=int.parse(m[3]!);}
  else if(r.statusCode==200){offset=0;total=r.contentLength;}
  else {if(r.statusCode==416&&offset>0)await part.delete();throw SetupHttpError('VVM',r.statusCode);}
  if(total<=offset||total>limit||(r.contentLength>=0&&r.contentLength!=total-offset))throw StateError('VVM容量不正');
  final out=await part.open(mode:offset==0?FileMode.write:FileMode.append);var count=offset,last=-1;
  try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();count+=bytes.length;if(count>total)throw StateError('VVM容量超過');await out.writeFrom(bytes);final pct=count*100~/total;if(pct!=last){last=pct;report('$pack.vvm $pct% / ${(count/1048576).toStringAsFixed(1)} / ${(total/1048576).toStringAsFixed(1)} MiB');}}await out.flush();}finally{await out.close();}
  if(count!=total)throw const SetupIncompleteTransfer('取得未完了・再開可能');
 }finally{cancel.client=null;client.close(force:true);}
 cancel.check();if(!await valid(part)){if(await part.exists())await part.delete();throw StateError('VVM SHA-256不一致');}cancel.check();return publishVerifiedSetupFile(part,target,check:cancel.check);
}
// Uses the shared AndroidSpeechAdapterE10d / StudioAppleVoice342 sequence, but FFI runs in an
// isolate. All CORE-owned pointers are freed with the matching API.
Uint8List _execute(String dictionary,String model,String mode,int style,String text,double speed,double volume,{VoiceScoreNote? note,Pointer<Void>? existingSession}){
 final lib=platform.openBundledVoice();
 final open=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Int32,Pointer<Pointer<Void>>),int Function(Pointer<Utf8>,Pointer<Utf8>,int,Pointer<Pointer<Void>>)>('avs_voice275_open');
 final close=lib.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('avs_voice275_close');
 final metas=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Void>),Pointer<Utf8> Function(Pointer<Void>)>('avs_voice275_metas');
 final freeJson=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_voice275_json_free');
 final freeWav=lib.lookupFunction<Void Function(Pointer<Uint8>),void Function(Pointer<Uint8>)>('avs_voice275_wav_free');
 final query=lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Utf8>,Uint32,Pointer<Pointer<Utf8>>),int Function(Pointer<Void>,Pointer<Utf8>,int,Pointer<Pointer<Utf8>>)>('avs_voice275_query');
 final synth=lib.lookupFunction<Int32 Function(Pointer<Void>,Pointer<Utf8>,Uint32,Pointer<UintPtr>,Pointer<Pointer<Uint8>>),int Function(Pointer<Void>,Pointer<Utf8>,int,Pointer<UintPtr>,Pointer<Pointer<Uint8>>)>('avs_voice275_synth');
 final d=dictionary.toNativeUtf8(),m=model.toNativeUtf8(),t=text.toNativeUtf8();final session=calloc<Pointer<Void>>(),q=calloc<Pointer<Utf8>>(),wav=calloc<Pointer<Uint8>>(),length=calloc<UintPtr>();
 Pointer<Utf8> metadata=nullptr,tuned=nullptr;
 void check(int rc){if(rc!=0)throw StateError('内蔵VOICEVOX失敗 $rc');}
 try{
  if(existingSession==null){check(open(d,m,mode=='voices'?0:1,session));}else{session.value=existingSession;}metadata=metas(session.value);if(metadata==nullptr)throw StateError('VVMメタデータなし');
  final raw=metadata.toDartString();if(utf8.encode(raw).length>1024*1024)throw const FormatException('VVMメタデータ上限');
  final list=jsonDecode(raw);if(list is! List||list.isEmpty)throw const FormatException('VVMメタデータ不正');
  if(mode=='voices')return Uint8List.fromList(utf8.encode(raw));
  if((mode!='synthesize'&&mode!='query')||!list.any((v)=>v is Map&&v['styles'] is List&&(v['styles'] as List).any((s)=>s is Map&&s['id']==style&&(s['type']==null||s['type']=='talk'))))throw StateError('VVMスタイル不一致');
  check(query(session.value,t,style,q));if(q.value==nullptr)throw StateError('AudioQueryなし');final data=jsonDecode(q.value.toDartString());if(data is! Map)throw const FormatException('AudioQuery不正');
  if(mode=='query'){final phrases=data['accent_phrases'];if(phrases is! List||phrases.isEmpty||phrases.length>64)throw const FormatException('Open JTalk解析結果不正');final bytes=utf8.encode(jsonEncode(phrases));if(bytes.length>100000)throw const FormatException('Open JTalk解析容量上限');return Uint8List.fromList(bytes);}
  if(note!=null){tuneVoiceScoreQuery(data,note);}else{data['speedScale']=speed;data['volumeScale']=volume;}tuned=jsonEncode(data).toNativeUtf8();check(synth(session.value,tuned,style,length,wav));
  if(wav.value==nullptr||length.value<44||length.value>32*1024*1024)throw const FormatException('WAV容量不正');
  return Uint8List.fromList(wav.value.asTypedList(length.value));
 }finally{if(metadata!=nullptr)freeJson(metadata);if(q.value!=nullptr)freeJson(q.value);if(wav.value!=nullptr)freeWav(wav.value);if(tuned!=nullptr)malloc.free(tuned);if(existingSession==null&&session.value!=nullptr)close(session.value);calloc.free(session);calloc.free(q);calloc.free(wav);calloc.free(length);malloc.free(d);malloc.free(m);malloc.free(t);}
}
void _checkWave(Uint8List bytes,{required bool audible}){
 final b=ByteData.sublistView(bytes);if(bytes.length<44||b.getUint32(4,Endian.little)+8!=bytes.length)throw const FormatException('WAV RIFF容量不正');
 bool format=false,found=false,signal=false;var i=12;
 while(i+8<=bytes.length){final tag=ascii.decode(bytes.sublist(i,i+4),allowInvalid:true),n=b.getUint32(i+4,Endian.little),start=i+8;if(n>bytes.length-start)throw const FormatException('WAVチャンク不正');
  if(tag=='fmt '){if(n<16||b.getUint16(start,Endian.little)!=1||b.getUint16(start+14,Endian.little)!=16)throw const FormatException('WAV PCM16以外');format=true;}
  if(tag=='data'){if(n==0||n.isOdd)throw const FormatException('WAV無音データ');found=true;for(var j=start;j<start+n;j+=2){if(b.getInt16(j,Endian.little)!=0){signal=true;break;}}}
  i=start+n+(n.isOdd?1:0);
 }
 if(!format||!found||(audible&&!signal))throw const FormatException('WAV合成検査失敗');
}
Future<Uint8List> _run(String dict,File model,String mode,int style,String text,double speed,double volume,BundledVoiceCancel cancel)async{
 cancel.check();if(text.contains('\u0000')||text.runes.length>400||style<0||style>0xffffffff||!speed.isFinite||speed<.5||speed>2||!volume.isFinite||volume<0||volume>2)throw const FormatException('VOICEVOX入力範囲');
 final path=model.path;final result=await inferenceMemory.runModel(InferenceWork.speech,await model.length(),()=>Isolate.run(()=>_execute(dict,path,mode,style,text,speed,volume)),check:cancel.check);cancel.check();if(mode=='synthesize')_checkWave(result,audible:volume>0);return result;
}
Set<int> _talkIds433(List rows)=>{for(final r in rows.whereType<Map>())for(final v in (r['styles'] as List).whereType<Map>())if(v['type']==null||v['type']=='talk')v['id'] as int};
Future<List<(File,List)>> _nativePacks433(Directory root,String dict,BundledVoiceCancel cancel)async{
 final base=_model(root),rows=jsonDecode(utf8.decode(await _run(dict,base,'voices',0,'',1,1,cancel))) as List;
 final result=<(File,List)>[(base,rows)],seen=_talkIds433(rows);
 for(final e in voicePackPins433.entries){if(e.key==0)continue;final file=File('${root.path}/${e.value}.vvm'),receipt=File('${root.path}/${e.value}.ready433');
   if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await FileSystemEntity.type(receipt.path,followLinks:false)!=FileSystemEntityType.file)continue;
   try{if(await receipt.length()>1024*1024)continue;final record=jsonDecode(await receipt.readAsString()) as Map,stat=await file.stat();if(record['sha']!=e.value||record['size']!=stat.size||record['modified']!=stat.modified.microsecondsSinceEpoch)continue;
     final models=record['rows'] as List,ids=_talkIds433(models);if(ids.isEmpty||seen.intersection(ids).isNotEmpty)continue;seen.addAll(ids);result.add((file,models));}catch(_){continue;}
 }
 return result;
}
Future<Uint8List> executeBundledVoice(String mode,{int? style,String? text,double speed=1,double volume=1,required BundledVoiceCancel cancel})async{
 if(_busy)throw StateError('内蔵VOICEVOX処理中');_busy=true;
 try{if(!await bundledVoicePresent())throw StateError('設定でVOICEVOXを導入・再検査してください');cancel.check();final dict=await platform.prepareBundledVoiceDictionary(),root=await _root(),packs=await _nativePacks433(root,dict,cancel);
 if(mode=='voices')return Uint8List.fromList(utf8.encode(jsonEncode([for(final p in packs)...p.$2])));
 final selected=packs.firstWhere((p)=>_talkIds433(p.$2).contains(style??0),orElse:()=>throw StateError('音源未導入'));
 final pin=selected.$1.uri.pathSegments.last.replaceFirst('.vvm','');if((await sha256.bind(selected.$1.openRead()).first).toString()!=pin)throw StateError('VVM SHA-256不一致');
 return await _run(dict,selected.$1,mode,style??0,text??'',speed,volume,cancel);}finally{_busy=false;}
}
Future<bool> installBundledPack433(int pack)async{
 if(!voicePackPins433.containsKey(pack)||!await bundledVoicePresent()||_busy)return false;if(pack==0)return true;
 final id='voicevox.pack.$pack';
 try{return await environmentTasks.run<bool>(id,(report)async{
 if(_busy)throw StateError('VOICEVOX処理中');_busy=true;final cancel=BundledVoiceCancel();environmentTasks.setCancellation(id,cancel.stop);
 try{final root=await _root(),dict=await platform.prepareBundledVoiceDictionary(),file=await _fetch(root,cancel,report,pack:pack);final rows=jsonDecode(utf8.decode(await _run(dict,file,'voices',0,'',1,1,cancel))) as List,ids=_talkIds433(rows);
 if(ids.isEmpty)throw StateError('トークスタイルなし');final existing=await _nativePacks433(root,dict,cancel);if(existing.where((p)=>p.$1.path!=file.path).any((p)=>_talkIds433(p.$2).intersection(ids).isNotEmpty))throw StateError('VVMスタイルID重複');
 report('$pack.vvm 合成検査');await _run(dict,file,'synthesize',ids.first,'こんにちは。',1,1,cancel);cancel.check();final stat=await file.stat(),pin=voicePackPins433[pack]!,receipt=File('${root.path}/$pin.ready433'),tmp=File('${receipt.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
 try{await tmp.writeAsString(jsonEncode({'sha':pin,'size':stat.size,'modified':stat.modified.microsecondsSinceEpoch,'rows':rows}),flush:true);cancel.check();await tmp.rename(receipt.path);}finally{if(await tmp.exists())await tmp.delete();}return true;
 }finally{_busy=false;}
 })==true;}catch(_){return false;}
}
Future<bool> setupBundledVoice(BuildContext context,{bool approvedWithAivisModel=false})async{
 if(!bundledVoiceAvailable)return false;
 try{return await environmentTasks.run<bool>(bundledVoiceEnvironment,(report)async{
  final approved=approvedWithAivisModel||(await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title:const Text('VOICEVOX CORE・音源導入'),content:const Text('同梱CORE 0.16.4・Open JTalk辞書を検査し、公式0.vvmを取得します。利用条件 https://voicevox.hiroshiba.jp/term/ と https://github.com/VOICEVOX/voicevox_vvm/releases/tag/0.16.4 を確認してください。合成中断は現在のネイティブ合成終了後に反映します。'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('承認して導入'))])))==true;
  if(!approved||!context.mounted)return null;if(_busy)throw StateError('VOICEVOX処理中');_busy=true;final cancel=BundledVoiceCancel();File? pending;environmentTasks.setCancellation(bundledVoiceEnvironment,cancel.stop);
  try{report('同梱辞書の準備・整合性検査');final dict=await platform.prepareBundledVoiceDictionary();cancel.check();final root=await _root();await root.create(recursive:true);final model=await _fetch(root,cancel,report);report('ずんだもん・四国めたん合成検査');for(final style in [2,3]){await _run(dict,model,'synthesize',style,'こんにちは。',1,1,cancel);}if(!await _valid(model))throw StateError('音源改変');cancel.check();environmentTasks.setCancellation(bundledVoiceEnvironment,null);pending=File('${root.path}/.ready-${DateTime.now().microsecondsSinceEpoch}.tmp');await pending.writeAsString(_sha,flush:true);await pending.rename('${root.path}/ready.txt');return true;
  }catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(bundledVoiceEnvironment,null);try{if(pending!=null&&await pending.exists())await pending.delete();}finally{_busy=false;}}
 },readyMessage:'同梱VOICEVOX・2話者合成検査成功')==true;}catch(_){return false;}
}

// Port of Foundation PythonVoiceR117/worker.py's single Synthesizer lifetime
// and StudioDirectSinging440's completed-note publication. The worker owns all
// native pointers on one isolate; the UI requests one note at a time, so a
// cancellation never abandons a live native session or starts another note.
Future<void> _voiceScoreWorker((SendPort,String,String,int) args) async {
 final (reply,dict,model,style)=args;
 final commands=ReceivePort();reply.send(commands.sendPort);
 Pointer<Pointer<Void>>? session;Pointer<Utf8>? d,m;
 void Function(Pointer<Void>)? close;
 try{
  final lib=platform.openBundledVoice();
  final open=lib.lookupFunction<Int32 Function(Pointer<Utf8>,Pointer<Utf8>,Int32,Pointer<Pointer<Void>>),int Function(Pointer<Utf8>,Pointer<Utf8>,int,Pointer<Pointer<Void>>)>('avs_voice275_open');
  close=lib.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('avs_voice275_close');
  session=calloc<Pointer<Void>>();d=dict.toNativeUtf8();m=model.toNativeUtf8();
  await for(final command in commands){
   if(command==null)break;
   if(command is! VoiceScoreNote)throw const FormatException('歌唱ワーカー要求不正');
   if(session.value==nullptr){final rc=open(d,m,1,session);if(rc!=0||session.value==nullptr)throw StateError('VOICEVOX歌唱セッション開始失敗 $rc');}
   final wav=_execute(dict,model,'synthesize',style,command.lyric,1,1,note:command,existingSession:session.value);
   final piece=fitVoiceScoreNote(wav,command.length*25);
   reply.send(TransferableTypedData.fromList([voiceScoreWave(piece)]));
  }
 }catch(e){reply.send('VOICEVOX歌唱ワーカー: $e');}
 finally{
  commands.close();if(session!=null){if(session.value!=nullptr)close?.call(session.value);calloc.free(session);}
  if(d!=null)malloc.free(d);if(m!=null)malloc.free(m);
 }
}
Future<Uint8List> _runVoiceScoreWorker(String dict,String path,VoiceScore score,int style,BundledVoiceCancel cancel,void Function(int,int) progress,{void Function(VoiceScoreNote,Uint8List)? onNote604})async{
 final replies=ReceivePort();final events=StreamIterator<dynamic>(replies);SendPort? commands;var exited=false;var spawned=false;
 Future<dynamic> next()async{
  if(!await events.moveNext())throw StateError('歌唱ワーカー応答なし');
  final value=events.current;if(value==null){exited=true;throw StateError('歌唱ワーカー終了');}return value;
 }
 try{
  await Isolate.spawn(_voiceScoreWorker,(replies.sendPort,dict,path,style),onExit:replies.sendPort,onError:replies.sendPort,errorsAreFatal:true);spawned=true;
  final port=await next();if(port is! SendPort)throw StateError('歌唱ワーカー初期化失敗: $port');commands=port;
  return await renderVoiceScorePieces(score,(note)async{
   cancel.check();port.send(note);final result=await next();cancel.check();
   if(result is! TransferableTypedData)throw StateError('歌唱ワーカー失敗: $result');
   return result.materialize().asUint8List();
  },cancel.check,progress,onNote604:onNote604);
 }finally{
  // Never kill an isolate mid-FFI call. Wait for its finally and onExit before
  // releasing the memory reservation and global voice gate.
  try{if(spawned&&!exited){commands?.send(null);while(await events.moveNext()){if(events.current==null){exited=true;break;}}}}
  finally{await events.cancel();replies.close();}
 }
}
Future<Uint8List> renderBundledVoiceScore(VoiceScore score,int style,BundledVoiceCancel cancel,void Function(int,int) progress,{void Function(VoiceScoreNote,Uint8List)? onNote604})async{
 score.validate();if(style<0||style>2147483647)throw const FormatException('スタイルID不正');
 if(_busy)throw StateError('内蔵VOICEVOX処理中');_busy=true;
 try{
  if(!await bundledVoicePresent())throw StateError('VOICEVOXを導入・再検査してください');cancel.check();
  final dict=await platform.prepareBundledVoiceDictionary(),root=await _root(),packs=await _nativePacks433(root,dict,cancel);
  final model=packs.firstWhere((p)=>_talkIds433(p.$2).contains(style),orElse:()=>throw StateError('歌唱音源未導入')).$1;
  final pin=model.uri.pathSegments.last.replaceFirst('.vvm','');final size=await model.length(),path=model.path;
  if((await sha256.bind(model.openRead()).first).toString()!=pin)throw StateError('VVM SHA-256不一致');cancel.check();
  final result=await inferenceMemory.runModel(InferenceWork.speech,size,()=>_runVoiceScoreWorker(dict,path,score,style,cancel,progress,onNote604:onNote604),check:cancel.check);
  cancel.check();if((await sha256.bind(model.openRead()).first).toString()!=pin)throw StateError('歌唱中に音源が変更されました');cancel.check();return result;
 }finally{_busy=false;}
}
