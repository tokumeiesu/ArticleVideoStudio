import 'avs_language822.dart';
import 'voice_pack433.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'audio_jobs.dart';
import 'core.dart';
import 'dock_services.dart';
import 'production_jobs.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'environment_openutau.dart';
import 'openutau_admission.dart';
import 'platform/native_library.dart' show environmentLlamaRid;
import 'daw_live_plugin.dart';
import 'bundled_voice.dart';
import 'environment_voice_execution.dart';
import 'environment_speech.dart' show setupSpeechRuntime,voicevoxEnvironment;
import 'voice_score295.dart';
import 'vocal_segments586.dart';
import 'vocal_speech_cache605.dart';
import 'vocal_openutau587.dart';
import 'vocal_expression600.dart';
import 'vocal_wave587.dart';
import 'vocal_audition598.dart';
import 'generation_analysis.dart' show GeneratedAudio470;
import 'mobile_openutau312.dart';
import 'bundled_teto_preparation.dart' show setupMobileTetoBank,mobileTetoBankDigest;
import 'aivis_score296.dart';
import 'environment_aivis.dart';
import 'bundled_aivis_frontend.dart';
import 'speech_production.dart' show SpeechVoice,parseSpeechVoices;
import 'daw_bus_stages.dart';
import 'daw_instrument_preview.dart';
import 'daw_timeline_instrument.dart';
import 'platform/native_library.dart' show applicationDataRoot,dawLegacyWorkerSupported,dawPythonRelativePath;

// Foundation StudioSetupRecovery445: explicit base interpreter, private venv,
// fixed wheels, dependency probe, and no shell or PATH-based fallback.
bool get dawDesktopRuntimeSupported=>dawLegacyWorkerSupported;
const _workerFiles=['score_bridge.py','Daw367/plugin.py','MidiR121/worker.py','MidiR128/worker.py','MidiR129a/openutau.py','MidiR129a/expression.py','Daw364/pitch.py','Daw364/analysis.py'];
String _python(Directory d)=>'${d.path}/$dawPythonRelativePath';
const _ready='numpy=2.2.6\npedalboard=0.9.17\n';
Future<Directory> _runtimeRoot() async=>Directory('${(await applicationDataRoot()).path}/daw/private-worker');
Future<String> _bounded(Stream<List<int>> stream) async {final out=<int>[];await for(final bytes in stream){final remaining=65536-out.length;if(remaining>0)out.addAll(bytes.take(remaining));}return const Utf8Decoder(allowMalformed:true).convert(out);}
Future<String> _run(String exe,List<String> args,Directory cwd,{Duration timeout=const Duration(minutes:10)}) async {
  if(!dawDesktopRuntimeSupported)throw UnsupportedError('デスクトップ専用の旧版ワーカー');
  final proc=await Process.start(exe,args,workingDirectory:cwd.path,runInShell:false,environment:{'PYTHONNOUSERSITE':'1','PYTHONDONTWRITEBYTECODE':'1'});
  final stdout=_bounded(proc.stdout),stderr=_bounded(proc.stderr);var timedOut=false;
  final code=await proc.exitCode.timeout(timeout,onTimeout:() async {timedOut=true;proc.kill();return proc.exitCode.timeout(const Duration(seconds:5),onTimeout:()=>-1);});
  if(timedOut)throw StateError('ワーカーが制限時間を超えました');
  final result=await stdout,err=await stderr;
  if(code!=0)throw StateError('ワーカー終了 $code\n$err\n$result');return result;
}
Future<void> _probe(String exe,Directory cwd) async {await _run(exe,['-I','-B','-c',"from importlib.metadata import version; import numpy; from pedalboard import load_plugin; assert version('numpy')=='2.2.6' and version('pedalboard')=='0.9.17' and callable(load_plugin)"],cwd,timeout:const Duration(seconds:30));}
Future<String> dawPrivatePython()=>_privatePython();
Future<String> _privatePython() async {
  final root=await _runtimeRoot(),ready=File('${root.path}/ready.txt');
  if(!await ready.exists()||await ready.readAsString()!=_ready||!await File(_python(root)).exists())throw StateError('専用ワーカー環境を導入してください');
  return _python(root);
}
Future<void> _stageWorkers(Directory d) async {
  for(final relative in _workerFiles){final bytes=await rootBundle.load('assets/daw_runtime/$relative');final file=File('${d.path}/$relative');await file.parent.create(recursive:true);await file.writeAsBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),flush:true);}
}
Future<void> _diagnose(String kind,Object error) async {try{final dir=Directory('${(await applicationDataRoot()).path}/daw/diagnostics');await dir.create(recursive:true);final log=File('${dir.path}/$kind-last.txt');final detail=error.toString();await log.writeAsString('${DateTime.now().toIso8601String()}\n${detail.length>65536?detail.substring(0,65536):detail}',flush:true);}catch(_){/* Original error remains visible. */}}
void _message(BuildContext c,String message){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(message)));}
Future<bool> _confirm(BuildContext c,String title,String body) async=>await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:Text(title),content:SingleChildScrollView(child:SelectableText(body)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(c,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(c,'gui.7c68ef8963cad3db')))]))??false;

/// Reuse a fixed, explicitly approved desktop interpreter; no PATH lookup.
Future<bool> setupDawWorker(BuildContext context,{ProductionJobs? jobs}) async {
  if(!dawDesktopRuntimeSupported)return false;
  final owner=jobs??DockServices.of(context).jobs;
  try{
    final result=await environmentTasks.run<bool>(dawEnvironment,(status) async {
      final root=await _runtimeRoot();if(!context.mounted)return null;
      if(await File('${root.path}/ready.txt').exists()) {await _probe(await _privatePython(),root);return true;}
      final exePath=await resolveDesktopPython(context,status);
      if(exePath==null)return null;
      if(!context.mounted)return null;
      await owner.run('DAWワーカー導入',(reporter) async {
        await root.parent.create(recursive:true);final lease=await File('${root.path}.lock').open(mode:FileMode.append);var locked=false,created=false,done=false;
        try{
          await lease.lock(FileLock.exclusive);locked=true;
          if(await root.exists())throw StateError('既存または未確認の環境は上書きしません: ${root.path}');
          await root.create();created=true;reporter.report(10);status('専用venv作成');
          await _run(exePath,['-I','-B','-m','venv',root.path],root);reporter.report(30);status('固定版wheelを導入中');
          final exe=_python(root);await _run(exe,['-I','-B','-m','pip','--isolated','install','--disable-pip-version-check','--no-input','--only-binary=:all:','--no-deps','--index-url','https://pypi.org/simple','numpy==2.2.6','pedalboard==0.9.17'],root);reporter.report(85);status('実行検査');
          await _probe(exe,root);await File('${root.path}/ready.txt').writeAsString(_ready,flush:true);done=true;
        }finally{try{if(created&&!done&&await root.exists())await root.delete(recursive:true);}finally{if(locked)await lease.unlock();await lease.close();}}
      });return true;
    });if(result==true)_message(context,'専用ワーカー環境の検証成功');return result==true;
  }catch(e){await _diagnose('setup',e);_message(context,'導入: $e');return false;}
}
Future<String?> _ensureDawPython(BuildContext context) async {
  try{return await _privatePython();}catch(_){if(!context.mounted||!await setupDawWorker(context))return null;return _privatePython();}
}

class _PluginRequest {const _PluginRequest(this.name,this.editor,this.instrument);final String name;final bool editor,instrument;}
Future<_PluginRequest?> _pluginDialog(BuildContext context,bool hasMidi) async {
  var name='',editor=false,instrument=hasMidi;
  return showDialog<_PluginRequest>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.c81f3c71fc38aab3')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.1f0cf79cb540529b')),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.2fd763c46c717264')),onChanged:(v)=>name=v),SwitchListTile(title: Text(avsMessage822(context,'gui.6487a015e793626e')),value:instrument,onChanged:hasMidi?(v)=>refresh(()=>instrument=v):null),if(!instrument) Text(avsMessage822(context,'gui.1c3e2b1bbe3c24a9')),SwitchListTile(title: Text(avsMessage822(context,'gui.6f084563a47464c9')),subtitle: Text(avsMessage822(context,'gui.8e9f042d6c9f4b29')),value:editor,onChanged:(v)=>refresh(()=>editor=v)), Text(avsMessage822(context,'gui.3d4277804972cef1'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,_PluginRequest(name.trim(),editor,instrument)),child: Text(avsMessage822(context,'gui.232d93c491dd93d5')))])));
}
Future<void> _publish(BuildContext context,DockServices original,int start,Object? revision,String wav,Directory result,String name,{void Function()? check}) async {
  final opus='${result.path}/render.opus';await runAudioJob({'op':'convert_opus','source':wav,'path':opus});check?.call();
  if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
  if(!identical(latest.jobs,original.jobs)||latest.focusGeneration!=original.focusGeneration||!latest.writable||latest.playing||latest.snapshot['revision']!=revision||latest.transport.tick!=start)throw StateError('編集先または再生位置が変更されました');
  latest.execute({'op':'add_media_source','name':name,'path':opus,'start':start,'loop_enabled':false,'expected_revision':revision});
}
Future<void> renderDawPlugin(BuildContext context,String plugin,Json? score) async {
  final s=DockServices.of(context);if(!s.writable||s.playing||s.jobs.get('DAWプラグイン')?.active==true)return;
  final revision=s.snapshot['revision'],start=s.transport.tick;
  Directory? work,result;var committed=false;
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;
    final request=await _pluginDialog(context,score!=null);if(request==null||!context.mounted)return;
    String? input;if(!request.instrument){final picked=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'PCM WAV',extensions:['wav'])]);if(picked==null||!context.mounted)return;input=picked.path;}
    await s.jobs.run('DAWプラグイン',(reporter) async {
      final root=await applicationDataRoot();final jobs=Directory('${root.path}/daw/jobs'),assets=Directory('${root.path}/assets');await jobs.create(recursive:true);await assets.create(recursive:true);
      final task=await jobs.createTemp('plugin-');work=task;final dest=await assets.createTemp('daw-plugin-');result=dest;
      await _stageWorkers(task);await _probe(exe,task);reporter.report(15);
      final script='${task.path}/Daw367/plugin.py',wav='${task.path}/out.wav';
      if(request.instrument){final data=File('${task.path}/score.json'),plan='${task.path}/plan.json';await data.writeAsString(jsonEncode(score),flush:true);await _run(exe,['-I','-B','${task.path}/score_bridge.py','plan',data.path,plan],task);await _run(exe,['-I','-B',script,request.editor?'--editor-instrument':'--instrument',plugin,plan,wav,request.name],task);}
      else{await _run(exe,['-I','-B',script,if(request.editor)'--editor-effect',plugin,input!,wav,request.name],task);}
      reporter.report(80);if(!context.mounted)throw StateError('ドックが閉じられました');await _publish(context,s,start,revision,wav,dest,'プラグイン音声');committed=true;
    });_message(context,'プラグイン音声を配置しました');
  }catch(e){await _diagnose('plugin',e);_message(context,'プラグイン: $e');}
  finally{final w=work,r=result;if(w!=null&&await w.exists())await w.delete(recursive:true);if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}

// Reuse the old verified private headless OpenUtau host. No synthetic fallback.
class _VocalBundle {const _VocalBundle(this.path,this.sha);final String path,sha;}
Future<_VocalBundle?> _chooseBundle(BuildContext context) async {
  final rid=environmentLlamaRid;
  if(rid!=null){
    final root=Directory('${(await applicationDataRoot()).path}/ai-runtime/openutau/$rid');
    var verified=await officialTetoBundle948(root,rid);
    if(verified==null&&context.mounted){
      final choice=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.5c2d819712e8de2d')),content: Text(avsMessage822(context,'gui.b8702812f1f4400b')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,'manual'),child: Text(avsMessage822(context,'gui.39cbdd5fae42170e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,'setup'),child: Text(avsMessage822(context,'gui.787460ff430c2fff')))]));
      if(choice==null||!context.mounted)return null;
      if(choice=='setup'){if(!await setupOpenUtau(context,teto:true))return null;verified=await officialTetoBundle948(root,rid);}
    }
    if(verified!=null&&context.mounted){
      final path=verified.path,sha=verified.sha;
      final use=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.17e1cb8818662449')),content: Text(avsMessage822(context,'gui.e133c884a99725f9')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.0ad6746b5b04f056'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.d91be513397ba6fe')))]));
      if(use==true)return _VocalBundle(path,sha);
      if(use==null)return null;
    }
  }
  if(!context.mounted)return null;
  final path=await getDirectoryPath();if(path==null||!context.mounted)return null;var hash='';
  return showDialog<_VocalBundle>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.e25ddafcbf572139')),content:Column(mainAxisSize:MainAxisSize.min,children:[SelectableText(path), Text(avsMessage822(context,'gui.164b88404b8baa12')),TextField(decoration:const InputDecoration(labelText:'manifest SHA-256'),onChanged:(v)=>refresh(()=>hash=v.trim().toLowerCase()))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)?()=>Navigator.pop(ctx,_VocalBundle(path,hash)):null,child: Text(avsMessage822(context,'gui.b11f80515824617f')))])));
}
Future<Json?> _vocalDialog(BuildContext context,Json score,Json registry) async {
  final singers=(registry['singers'] as List).cast<Json>(),phonemizers=(registry['phonemizers'] as List).cast<String>();if(singers.isEmpty||phonemizers.isEmpty)throw StateError('歌手またはphonemizerがありません');
  final notes=(score['notes'] as List).cast<Json>();final channels=<String>{for(final n in notes)if(n['channel']!=9)'${n['track']}:${n['channel']}'};if(channels.isEmpty)throw StateError('歌唱用の音符がありません');
  var channel=channels.first,singer=singers.first['id'] as String,phonemizer=phonemizers.first,source='',license='';
  return showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.198e093d0a860a76')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.e2ef85d717ba0b08')),DropdownButton<String>(isExpanded:true,value:channel,items:[for(final c in channels)DropdownMenuItem(value:c,child:Text('Track:CH $c'))],onChanged:(v){if(v!=null)refresh(()=>channel=v);}),DropdownButton<String>(isExpanded:true,value:singer,items:[for(final row in singers)DropdownMenuItem(value:row['id'] as String,child:Text('${row['name']}',overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>singer=v);}),DropdownButton<String>(isExpanded:true,value:phonemizer,items:[for(final p in phonemizers)DropdownMenuItem(value:p,child:Text(p,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>phonemizer=v);}),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.c4f703956a8946a1')),onChanged:(v)=>refresh(()=>source=v.trim())),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.83f3f598b62ffd4c')),onChanged:(v)=>refresh(()=>license=v.trim()))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:source.isEmpty||license.isEmpty?null:(){final parts=channel.split(':');Navigator.pop(ctx,{'score':score,'track':int.parse(parts[0]),'channel':int.parse(parts[1]),'config':{'singer':singer,'phonemizer':phonemizer,'source':source,'license':license}});},child: Text(avsMessage822(context,'gui.61442e3a9acd9005')))])));
}
Future<void> renderMobileDawVocal(BuildContext context,Json score)async{
 final s=DockServices.of(context);if(!mobileOpenUtauAvailable||!s.writable||s.playing||s.jobs.get('モバイルOpenUtau歌唱')?.active==true)return;
 final revision=s.snapshot['revision'],start=s.transport.tick;Directory? result;var committed=false;final session=MobileOpenUtauSession();
 try{
  if(!await setupMobileTetoBank(context,forHost:true)||!context.mounted)return;
  await s.jobs.run('モバイルOpenUtau歌唱',(reporter)async{
   final wav=await session.run((root,registry,digest)async{
    if(!context.mounted)throw const ProductionCancelled();final selected=await _vocalDialog(context,score,registry);if(selected==null)throw const ProductionCancelled();session.check();
    final config=selected['config'] as Json;final parts=mobileOpenUtauMidiParts807(score,selected['track'] as int,selected['channel'] as int);reporter.report(25);
    final bytes=await renderOpenUtauParts587(parts,'mobile312:$digest',config,(part)=>session.render(root,mobileOpenUtauPlan(part),config['singer'] as String,config['phonemizer'] as String),session.check,(done,total)=>reporter.report(25+done*50~/total));session.check();
    verifyAssembledOpenUtau807(bytes,parts.last.offset+parts.last.score.ticks);
    final assets=Directory('${(await applicationDataRoot()).path}/assets');await assets.create(recursive:true);final dest=await assets.createTemp('mobile-vocal-');result=dest;
    await File('${dest.path}/receipt.json').writeAsString(jsonEncode({'provider':'OpenUtau Core WORLDLINE','voicebankSha256':digest,'wavSha256':sha256.convert(bytes).toString(),'config':config,'phrases':[for(final p in parts){'offsetTicks':p.offset,'plan':mobileOpenUtauPlan(p.score)}]}),flush:true);return bytes;
   },(_)=>reporter.report(20));session.check();final dest=result!;final file=File('${dest.path}/singing.wav');await file.writeAsBytes(wav,flush:true);reporter.report(80);
   if(!context.mounted)throw const ProductionCancelled();await _publish(context,s,start,revision,file.path,dest,'OpenUtau WORLDLINE 歌唱',check:session.check);committed=true;try{await file.delete();}catch(_){}
  },onCancel:session.cancel);_message(context,'OpenUtau WORLDLINE歌唱を配置しました');
 }catch(e){await _diagnose('mobile-openutau',e);_message(context,'OpenUtau: $e');}finally{final d=result;if(!committed&&d!=null&&await d.exists())await d.delete(recursive:true);}
}

Future<void> renderDawVocal(BuildContext context,Json score) async {
  final s=DockServices.of(context);if(!s.writable||s.playing||s.jobs.get('DAW歌唱')?.active==true)return;
  final revision=s.snapshot['revision'],start=s.transport.tick;Directory? work,result;var committed=false,cancelled808=false;File? cancelFile808;
  void check808(){if(cancelled808||!context.mounted)throw const ProductionCancelled();}
  void cancel808(){cancelled808=true;try{cancelFile808?.writeAsStringSync('stop',flush:true);}catch(_){}}
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;final bundle=await _chooseBundle(context);if(bundle==null||!context.mounted)return;
    await s.jobs.run('DAW歌唱',(reporter) async {
      final root=await applicationDataRoot();final jobs=Directory('${root.path}/daw/jobs'),assets=Directory('${root.path}/assets');await jobs.create(recursive:true);await assets.create(recursive:true);final task=await jobs.createTemp('vocal-');work=task;
      await _stageWorkers(task);
      for(final entry in {'openutau_admission.py':'assets/daw_runtime/openutau_admission.py','inference_budget.py':'assets/environment/inference_budget.py'}.entries){await File('${task.path}/${entry.key}').writeAsString(await rootBundle.loadString(entry.value),flush:true);}
      final script='${task.path}/openutau_admission.py',list='${task.path}/list';
      final cachePath='${root.path}/daw/openutau-cache589';
      check808();cancelFile808=File('${task.path}/cancel808');
      try{await runOpenUtauAdmission(bundle.path,bundle.sha,render:false,run:()=>_run(exe,['-I','-B',script,'openutau-list',bundle.path,list,'--runtime',bundle.path,'--sha256',bundle.sha,'--cache',cachePath,'--cancel-file',cancelFile808!.path],task));reporter.report(30);}catch(_){check808();rethrow;}
      check808();
      final receipt=jsonDecode(await File('$list/receipt.json').readAsString()) as Json;if(!context.mounted)throw StateError('ドックが閉じられました');final selection=await _vocalDialog(context,score,receipt['registry'] as Json);if(selection==null)throw StateError('歌唱生成を取り消しました');
      final config=selection['config'] as Json;final parts=openUtauParts587(splitVocalScore586(score,selection['track'] as int,selection['channel'] as int,minNoteTicks:openUtauMinNoteTicks775));
      check808();
      final request=File('${task.path}/batch808.json'),out='${task.path}/output';
      await request.writeAsString(jsonEncode(desktopOpenUtauMidiBatch808(parts,config)),flush:true);check808();
      try{
        await runOpenUtauAdmission(bundle.path,bundle.sha,render:true,run:()=>_run(exe,['-I','-B',script,'openutau-batch',request.path,out,'--runtime',bundle.path,'--sha256',bundle.sha,'--cache',cachePath,'--cancel-file',cancelFile808!.path],task,timeout:const Duration(minutes:30)));
      }catch(_){check808();rethrow;}
      check808();reporter.report(60);
      final wav=await renderDesktopOpenUtauMidi808(parts,bundle.sha,config,(i)=>readVocalReceipt603('$out/phrase-$i',bundle.sha,parts[i].score),check808,(done,total)=>reporter.report(60+done*20~/total));
      final dest=await assets.createTemp('daw-vocal-');result=dest;final output=File('${task.path}/singing.wav');await output.writeAsBytes(wav,flush:true);
      await File('${dest.path}/receipt.json').writeAsString(jsonEncode({'schema':808,'provider':'OpenUtau','voicebankSha256':bundle.sha,'wavSha256':sha256.convert(wav).toString(),'config':config,'phrases':parts.length}),flush:true);
      check808();if(!context.mounted)throw const ProductionCancelled();await _publish(context,s,start,revision,output.path,dest,'OpenUtau',check:check808);committed=true;
    },onCancel:cancel808);_message(context,'OpenUtau歌唱を配置しました');
  }on ProductionCancelled{/* No partial publication. */}catch(e){await _diagnose('openutau',e);_message(context,'OpenUtau: $e');}
  finally{final w=work,r=result;if(w!=null&&await w.exists())await w.delete(recursive:true);if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}

const dawVoiceScoreEnvironment='voicevox.score';
bool get dawVoiceScoreAvailable=>bundledVoiceAvailable||environmentLlamaRid!=null;
Future<bool> setupDawVoiceScore(BuildContext context)async{
 if(!dawVoiceScoreAvailable)return false;
 if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return false;}
 if(!context.mounted)return false;
 try{return await environmentTasks.run<bool>(dawVoiceScoreEnvironment,(report)async{
  if(!await _confirm(context,'VOICEVOX 読み上げ歌唱検査','既存の読み上げモデルで2音を合成し、発音時間とPCMを検査します。歌唱専用モデルではありません。利用条件 https://voicevox.hiroshiba.jp/term/')||!context.mounted)return null;
  final voice=InstalledVoicevox();environmentTasks.setCancellation(dawVoiceScoreEnvironment,voice.cancel);
  try{final wav=await voice.renderScore(const VoiceScore([VoiceScoreNote(0,480,69,80,'あ'),VoiceScoreNote(720,480,72,80,'い')],1440),3,(a,b)=>report('読み上げ歌唱検査 $a/$b'));voice.check();if(wav.length!=44+1440*50)throw StateError('歌唱検査長不一致');return true;}finally{environmentTasks.setCancellation(dawVoiceScoreEnvironment,null);}
 },readyMessage:'読み上げ歌唱PCM・長さ検査成功（歌唱専用モデルではありません）')==true;}catch(_){return false;}
}

// Reading-model singing is independent of the OpenUtau renderer. The edited
// source MIDI is retained and generated audio is published as ordinary Opus.
Future<void> renderDawVoiceScore(BuildContext context,Json score) async {
 final s=DockServices.of(context);if(!dawVoiceScoreAvailable||!s.writable||s.playing||s.jobs.get('VOICEVOX 読み上げ歌唱')?.active==true)return;
 final revision=s.snapshot['revision'],start=s.transport.tick;
 final channels=(score['notes'] as List).map((n)=>"${n['track']}:${n['channel']}").toSet().toList()..sort();if(channels.isEmpty){_message(context,'歌詞付きMIDIを選択してください');return;}
 var channel=channels.first,style=3;final selection=await showDialog<(String,int)>(context:context,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.d2383989ca60e8a4')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.43e1c935328ceb3e')),DropdownButton<String>(value:channel,items:[for(final v in channels)DropdownMenuItem(value:v,child:Text('Track:CH $v'))],onChanged:(v){if(v!=null)refresh(()=>channel=v);}),DropdownButton<int>(value:style,items: [DropdownMenuItem(value:2,child:Text(avsMessage822(context,'gui.51c03bb8bad28b82'))),DropdownMenuItem(value:3,child:Text(avsMessage822(context,'gui.10734a9d2f00a470')))],onChanged:(v){if(v!=null)refresh(()=>style=v);})])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,(channel,style)),child: Text(avsMessage822(context,'gui.55fd6c4e5d88c392')))])));
 if(selection==null||!context.mounted)return;Directory? result;var committed=false;final voice=InstalledVoicevox();var cancelled=false;
 void check(){if(cancelled)throw const ProductionCancelled();}
 try{
  final parts=selection.$1.split(':'),plan=VoiceScore.fromMidi(score,int.parse(parts[0]),int.parse(parts[1]));
  if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return;}
  if(!context.mounted)return;
  await s.jobs.run('VOICEVOX 読み上げ歌唱',(reporter)async{
   final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dest=await root.createTemp('voice-score-');result=dest;
   late final Uint8List wav;try{wav=await voice.renderScore(plan,selection.$2,(a,b)=>reporter.report(a*85~/b));}catch(_){check();rethrow;}check();
   final file=File('${dest.path}/singing.wav');await file.writeAsBytes(wav,flush:true);check();
   await File('${dest.path}/receipt.json').writeAsString(jsonEncode({'provider':'VOICEVOX CORE talk score','styleId':selection.$2,'credit':selection.$2==2?'VOICEVOX: 四国めたん':'VOICEVOX: ずんだもん','terms':'https://voicevox.hiroshiba.jp/term/','sampleRate':24000,'samples':plan.ticks*25,'sourceTrackChannel':selection.$1,'wavSha256':sha256.convert(wav).toString()}),flush:true);check();
   if(!context.mounted)throw StateError('ドックが閉じられました');await _publish(context,s,start,revision,file.path,dest,selection.$2==2?'VOICEVOX: 四国めたん 読み上げ歌唱':'VOICEVOX: ずんだもん 読み上げ歌唱',check:check);committed=true;
   // Keep only the published Opus and provenance. Cleanup failure is nonfatal.
   try{await file.delete();}catch(_){}
  },onCancel:(){cancelled=true;voice.cancel();});_message(context,'VOICEVOX 読み上げ歌唱を配置しました');
 }catch(e){if(cancelled){_message(context,'読み上げ歌唱を中断しました');}else{await _diagnose('voice-score',e);_message(context,'VOICEVOX 歌唱: $e');}}
 finally{final r=result;if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}

const dawAivisScoreEnvironment='aivis.score';
bool get dawAivisScoreAvailable=>bundledAivisAcousticAvailable||environmentLlamaRid!=null;
Future<bool> _ensureAivisScore(BuildContext context)async{
 if(!dawAivisScoreAvailable)return false;
 if(bundledAivisAcousticAvailable){if(await bundledAivisAcousticPresent())return true;return context.mounted&&await setupBundledAivisAcoustic(context);}
 if(await aivisInstallPresent())return true;return context.mounted&&await setupAivisRuntime(context);
}
const _aivisScoreTerms='読み上げモデルを音符ごとに合成し、推定F0・時間伸縮で補正します。歌唱専用モデルではありません。無声音は原音程を保持し、音程精度は保証されません。AivisSpeechと選択音源の利用条件（歌唱転用・クレジットを含む）を確認してください。https://aivis-project.com/terms/';
Future<SpeechVoice?> _chooseAivisScoreVoice(BuildContext context,List<SpeechVoice> voices)async=>showDialog<SpeechVoice>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.b5c55841587048dd')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[const SelectableText(_aivisScoreTerms),for(final v in voices)ListTile(title:Text(v.name),subtitle:Text(avsFormat822(context,'format.cfc8f6821eca828d',{'v1': (v.id).toString()})),onTap:()=>Navigator.pop(c,v))]))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
Future<bool> setupDawAivisScore(BuildContext context)async{
 try{if(!await _ensureAivisScore(context)||!context.mounted)return false;
 return await environmentTasks.run<bool>(dawAivisScoreEnvironment,(report)async{
  var cancelled=false;final catalogue=AivisScoreClient();environmentTasks.setCancellation(dawAivisScoreEnvironment,(){cancelled=true;catalogue.cancel();});
  late final List<SpeechVoice> voices;try{voices=await catalogue.voices();}finally{await catalogue.close();}
  if(cancelled||!context.mounted)return null;environmentTasks.setCancellation(dawAivisScoreEnvironment,null);final selected=await _chooseAivisScoreVoice(context,voices);if(selected==null||!context.mounted)return null;
  final client=AivisScoreClient();environmentTasks.setCancellation(dawAivisScoreEnvironment,client.cancel);
  try{client.check();
   final score=const VoiceScore([VoiceScoreNote(0,480,69,80,'あ'),VoiceScoreNote(720,480,72,80,'い')],1440);
   final wav=await client.render(score,selected.id,(a,b)=>report('Aivis歌唱PCM検査 $a/$b'));verifyVoiceScoreWave(score,wav);client.check();return true;
  }finally{try{await client.close();}finally{environmentTasks.setCancellation(dawAivisScoreEnvironment,null);}}
 },readyMessage:'Aivis読み上げ歌唱PCM・長さ検査成功（音程精度未測定）')==true;}catch(_){return false;}
}
Future<void> renderDawAivisScore(BuildContext context,Json score)async{
 final s=DockServices.of(context);const job='AivisSpeech 読み上げ歌唱';if(!dawAivisScoreAvailable||!s.writable||s.playing||s.jobs.get(job)?.active==true)return;
 final revision=s.snapshot['revision'],start=s.transport.tick;
 final channels=(score['notes'] as List).map((n)=>"${n['track']}:${n['channel']}").toSet().toList()..sort();if(channels.isEmpty){_message(context,'歌詞付きMIDIを選択してください');return;}
 var channel=channels.first;final selectedChannel=await showDialog<String>(context:context,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.e472f65d2bdbfd1c')),content:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.4420e987e2bcee63')),DropdownButton<String>(value:channel,items:[for(final v in channels)DropdownMenuItem(value:v,child:Text('Track:CH $v'))],onChanged:(v){if(v!=null)refresh(()=>channel=v);})]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,channel),child: Text(avsMessage822(context,'gui.f0222d825a3cfe91')))])));
 if(selectedChannel==null||!context.mounted)return;Directory? result;var committed=false,cancelled=false;AivisScoreClient? active;
 void check(){if(cancelled)throw const ProductionCancelled();}
 try{final parts=selectedChannel.split(':'),plan=VoiceScore.fromMidi(score,int.parse(parts[0]),int.parse(parts[1]));if(!await _ensureAivisScore(context)||!context.mounted)return;
  // Release catalogue session before showing a dialog; no idle model reservation.
  final catalogue=AivisScoreClient();late final List<SpeechVoice> voices;try{voices=await catalogue.voices();}finally{await catalogue.close();}
  if(!context.mounted)return;final voice=await _chooseAivisScoreVoice(context,voices);if(voice==null||!context.mounted)return;
  await s.jobs.run(job,(reporter)async{
   final client=AivisScoreClient();active=client;late final Uint8List wav;
   try{check();wav=await client.render(plan,voice.id,(a,b)=>reporter.report(a*85~/b));}catch(_){check();rethrow;}finally{try{await client.close();}finally{active=null;}}
   check();final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);final dest=await root.createTemp('aivis-score-');result=dest;
   final file=File('${dest.path}/singing.wav');await file.writeAsBytes(wav,flush:true);check();
   await File('${dest.path}/receipt.json').writeAsString(jsonEncode({'provider':'AivisSpeech talk + F0/WSOLA','styleId':voice.id,'credit':voice.name,'terms':'https://aivis-project.com/terms/','sourceTrackChannel':selectedChannel,'sampleRate':24000,'samples':plan.ticks*25,'wavSha256':sha256.convert(wav).toString()}),flush:true);check();
   if(!context.mounted)throw StateError('ドックが閉じられました');await _publish(context,s,start,revision,file.path,dest,'AivisSpeech: ${voice.name} 読み上げ歌唱',check:check);committed=true;
   try{await file.delete();}catch(_){}
  },onCancel:(){cancelled=true;active?.cancel();});_message(context,'AivisSpeech 読み上げ歌唱を配置しました');
 }catch(e){if(cancelled){_message(context,'Aivis歌唱を中断しました');}else{await _diagnose('aivis-score',e);_message(context,'Aivis歌唱: $e');}}
 finally{final r=result;if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}

// Explicitly arm one session-only MAIN preview effect. No saved project can
// automatically load a third-party binary. Authorized chains can export WAV.
Future<void> chooseDawLaneInsert(BuildContext context,String plugin) async {
  final s=DockServices.of(context);if(!s.writable||s.playing)return;
  final lanes=s.items('lanes').where((l)=>l['locked']!=true).toList();if(lanes.isEmpty)return;
  final id=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.a6bf04a1941428af')),children:[for(final lane in lanes)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,lane['id'] as String),child:Text(lane['name'] as String))]));
  if(id==null||!context.mounted)return;
  final latest=DockServices.of(context);if(!identical(latest.snapshot,s.snapshot)||latest.playing||!latest.writable)return;
  await chooseDawMainInsert(context,plugin,lane:id);
}
Future<void> chooseDawBusInsert(BuildContext context,String plugin) async {
  final s=DockServices.of(context);if(!s.writable||s.transport.running)return;
  final ids=dawBusStageIds(s.project);if(ids.isEmpty){_message(context,'BUS / RETURNを先に追加してください');return;}
  final id=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.e8eda64d3e6a2311')),children:[for(final id in ids)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,id),child:Text(dawBusStageLabel(id)))]));
  if(id==null||!context.mounted)return;final latest=DockServices.of(context);if(!identical(latest.snapshot,s.snapshot)||latest.transport.running||!latest.writable)return;
  await chooseDawMainInsert(context,plugin,bus:id);
}
Future<void> chooseDawMainInsert(BuildContext context,String plugin,{String? lane,int? bus}) async {
  final s=DockServices.of(context);if(!dawDesktopRuntimeSupported||!s.writable||s.playing||s.jobs.get('DAW MAIN試聴')?.active==true)return;
  String name='';
  final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(bus!=null?dawBusStageLabel(bus)+avsMessage822(context,'gui.92daa3b8c723aa65'):lane==null?avsMessage822(context,'gui.0324480bbcd72a5f'):avsMessage822(context,'gui.071166b1b1e7826c')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[SelectableText(plugin),Text(bus!=null?avsMessage822(context,'gui.1bd127a07bf08c84'): avsFormat822(context,'format.7102b6aa2f218f2d',{'v1': (lane==null?avsMessage822(context,'gui.2d1f249932bd98fa'):avsFormat822(context,'format.6d3e1c45f527a960',{'v1': (lane).toString()})).toString()})),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.f17a12d52cfbb532')),onChanged:(v)=>name=v.trim())])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1234d62dde41cc0a')))]));
  if(approved!=true||!context.mounted)return;
  Directory? work;
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;
    await s.jobs.run('DAW MAIN試聴',(reporter) async {
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('main-fx-probe-');work=task;
      await _stageWorkers(task);await _probe(exe,task);reporter.report(30);
      final script='${task.path}/Daw367/plugin.py';final raw=await _run(exe,['-I','-B',script,'--params',plugin,name],task,timeout:const Duration(seconds:30));
      final rows=jsonDecode(raw) as List;final config=DawLiveInsert(python:exe,plugin:plugin,name:name,parameters:[for(final row in rows)DawLiveParameter.fromJson(row as Map)]);
      final test=DawLiveEffectSession(config,allowExportLatency:true);try{await test.open(script,task.path);await test.process(Uint8List(2048));}finally{await test.close();}reporter.report(90);
      if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
      if(!identical(latest.snapshot,s.snapshot)||latest.playing||!latest.writable)throw StateError('プロジェクトまたは再生状態が変更されました');
      if(bus!=null){latest.transport.setBusPreviewInsert(DawBusPreviewInsert(bus,dawBusGraphIdentity(latest.project),config));}else if(lane==null){latest.transport.setMainPreviewInsert(config);}else{latest.transport.setLanePreviewInsert(DawLanePreviewInsert(lane,config));}
    });_message(context,bus!=null?'BUS外部FXを接続しました':lane==null?'MAIN試聴インサートを接続しました':'レーン試聴インサートを接続しました');
  }catch(e){await _diagnose('main-preview',e);_message(context,'MAIN試聴: $e');}
  finally{final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}
}

// All three insert targets share the same editor/preset/curve implementation.
Future<void> editDawBusInsert(BuildContext context,DawBusPreviewInsert entry) => editDawMainInsert(context,entry.config,bus:entry);
Future<void> editDawLaneInsert(BuildContext context,DawLanePreviewInsert insert) => editDawMainInsert(context,insert.config,lane:insert);
bool _fxAttached(DockServices s,DawLiveInsert config,DawLanePreviewInsert? lane,DawBusPreviewInsert? bus)=>bus!=null?s.transport.busPreviewInserts.contains(bus)&&bus.graph==dawBusGraphIdentity(s.transport.project):lane!=null?s.transport.lanePreviewInserts.contains(lane):identical(s.transport.mainPreviewInsert,config);
Future<void> editDawMainInsert(BuildContext context,DawLiveInsert config,{DawLanePreviewInsert? lane,DawBusPreviewInsert? bus}) async {
  final s=DockServices.of(context);if(!s.writable||!_fxAttached(s,config,lane,bus))return;
  final action=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:Text(avsFormat822(context,'format.9198f9b4fb83c321',{'v1': (bus?.label ?? lane?.lane ?? "MAIN").toString(), 'v2': (config.label).toString()})),content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.1841c7fc07f9fe20')),if(config.curve!=null)Text(avsFormat822(context,'format.0f9a421bc069c549',{'v1': (config.curve!.parameter.name).toString()})),if(config.parameters.isEmpty) Text(avsMessage822(context,'gui.91f376aee387c570')),for(final p in config.parameters)Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text('${p.name}: ${config.value(p).toStringAsFixed(3)}${config.curve?.parameter==p?avsMessage822(context,'gui.b7b6648a2fba25a6'):""}'),Slider(value:config.value(p),min:p.minimum,max:p.maximum,onChanged:s.transport.preparedBus||s.transport.preparingAudio||p.maximum==p.minimum||config.curve?.parameter==p?null:(v){if(!s.transport.preparedBus&&!s.transport.preparingAudio&&_fxAttached(s,config,lane,bus))refresh(()=>config.setValue(p,v));})]),const Divider(),Wrap(children:[for(final item in [('curve','オートメーション'),('save','プリセット保存'),('load','プリセット読込'),('editor','専用GUI')])TextButton(onPressed:s.transport.running?null:()=>Navigator.pop(ctx,item.$1),child:Text(item.$2))])]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))])));
  if(action==null||!context.mounted)return;
  if(action=='curve'){await _editFxCurve(context,config,lane:lane,bus:bus);}else{await _presetAction(context,config,action,lane:lane,bus:bus);}
}

// Explicit preset import only for the currently approved effect. Never use a
// preset's path as an instruction to load a binary. Native editor is a fresh
// instance, committed only after a successful state + audio admission probe.
const _presetLimit=1500000;
Map<String,dynamic>? _curveJson(DawFxCurve? c)=>c==null?null:{'id':c.parameter.id,'mode':c.mode,'points':[for(final p in c.points)[p.frame,p.value]]};
DawFxCurve? _readCurve(DawLiveInsert c,dynamic raw){
  if(raw==null)return null;
  final map=raw as Map,parameter=c.parameters.singleWhere((p)=>p.id==map['id']);
  final points=map['points'] as List;if(points.length>32)throw const FormatException('FX curve point count');
  return DawFxCurve(parameter,map['mode'] as String,[for(final p in points)DawFxPoint(p[0] as int,(p[1] as num).toDouble())]);
}
// Foundation StudioFxSpec387 / RestoreFx387: inert project snapshot, explicit
// authorization before any native load. Interpreter is resolved locally, never
// accepted from the serialized project. Existing approved preset state is kept.
List<Json> savedDawFx(Json project)=>((project['daw_saved_fx'] as List?)??[]).cast<Json>();
Json _savedFxEntry(DawLiveInsert c,String? lane,{DawBusPreviewInsert? bus})=>{
  if(bus!=null)...{'bus':bus.id,'bus_graph':bus.graph},
  'lane':lane,'plugin':c.plugin,'name':c.name,
  'values':[for(final p in c.parameters)[p.id,c.value(p)]],
  'state':c.savedState==null?null:base64Encode(c.savedState!), 'curve':_curveJson(c.curve),
};
void storeDawFxChain(BuildContext context,{bool clear=false}){
  final s=DockServices.of(context);if(!s.writable||s.transport.running)return;
  try{
    final main=s.transport.mainPreviewInsert;
    final entries=<Json>[if(!clear)...[if(main!=null)_savedFxEntry(main,null),for(final fx in s.transport.lanePreviewInserts)_savedFxEntry(fx.config,fx.lane),for(final fx in s.transport.busPreviewInserts)_savedFxEntry(fx.config,null,bus:fx)]];
    s.execute({'op':'set_daw_saved_fx','entries':entries,'expected_revision':s.snapshot['revision']});
    _message(context,clear?'保存済み設定を削除しました（現在の試聴接続は変更しません）':'現在のFX設定をプロジェクトに記録しました。プロジェクトを保存してください');
  }catch(e){_message(context,'FX設定保存: $e');}
}
Future<void> restoreDawFxChain(BuildContext context) async {
  final s=DockServices.of(context);final entries=savedDawFx(s.project);
  if(!dawDesktopRuntimeSupported||!s.writable||s.transport.running||entries.isEmpty||s.jobs.get('DAW FX復元')?.active==true)return;
  final previousMain=s.transport.mainPreviewInsert,previousLanes=s.transport.lanePreviewInserts,previousBuses=s.transport.busPreviewInserts;
  bool current(){if(!context.mounted)return false;final now=DockServices.of(context);return identical(now.snapshot,s.snapshot)&&identical(now.transport,s.transport)&&now.writable&&!now.transport.running&&identical(now.transport.mainPreviewInsert,previousMain)&&identical(now.transport.lanePreviewInserts,previousLanes)&&identical(now.transport.busPreviewInserts,previousBuses);}
  if(entries.any((e)=>e['bus']!=null&&(e['bus_graph']!=dawBusGraphIdentity(s.project)||!dawBusStageIds(s.project).contains(e['bus'])))){_message(context,'保存済みBUS構成が変更されました。設定を解除し再接続してください');return;}
  final approved=await _confirm(context,'保存済みFXを復元', '以下のネイティブプラグインを実行し、保存済み状態を読み込みます。すべて信頼できる場合だけ承認してください。現在の試聴接続は全件の検査が成功した場合のみ置き換えます。\n'+entries.map((e)=>"${e['bus']!=null?dawBusStageLabel(e['bus'] as int):e['lane']??'MAIN'}: ${e['plugin']} (${e['name']})").join('\n'));
  if(!approved||!current())return;
  Directory? work;
  try{
    final exe=await _privatePython();
    await s.jobs.run('DAW FX復元',(reporter)async{
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('saved-fx-');work=task;
      await _stageWorkers(task);await _probe(exe,task);final script='${task.path}/Daw367/plugin.py';
      DawLiveInsert? main;final lanes=<DawLanePreviewInsert>[],buses=<DawBusPreviewInsert>[];
      for(var i=0;i<entries.length;i++){
        if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
        final e=entries[i],plugin=e['plugin'] as String,name=e['name'] as String;final bus=e['bus'] as int?;
        final kind=await FileSystemEntity.type(plugin);if(kind!=FileSystemEntityType.file&&kind!=FileSystemEntityType.directory)throw StateError('プラグインが見つかりません: $plugin');
        final rawState=e['state'] as String?;final state=rawState==null?null:base64Decode(rawState);
        if(state!=null&&(state.isEmpty||state.length>dawStateLimit))throw const FormatException('Plugin state size');
        final args=['-I','-B',script,state==null?'--params':'--params-state201',plugin,name];
        if(state!=null){final f=File('${task.path}/state-$i.bin');await f.writeAsBytes(state,flush:true);args.add(f.path);}
        final raw=await _run(exe,args,task,timeout:const Duration(seconds:30));
        final config=DawLiveInsert(python:exe,plugin:plugin,name:name,savedState:state,parameters:[for(final p in jsonDecode(raw) as List)DawLiveParameter.fromJson(p as Map)]);
        final values=e['values'] as List;if(values.length!=config.parameters.length)throw StateError('プラグインのパラメーター構成が変わりました: $plugin');
        for(final row in values){final p=config.parameters.singleWhere((p)=>p.id==row[0]);final value=(row[1] as num).toDouble();if(p.validate(value)!=value)throw const FormatException('Plugin parameter changed');config.setValue(p,value);}
        config.setCurve(_readCurve(config,e['curve']));
        final test=DawLiveEffectSession(config,allowExportLatency:true);try{await test.open(script,task.path);await test.process(Uint8List(2048));}finally{await test.close();}
        final lane=e['lane'] as String?;if(bus!=null){buses.add(DawBusPreviewInsert(bus,e['bus_graph'] as String,config));}else if(lane==null){if(main!=null)throw StateError('Duplicate MAIN');main=config;}else{lanes.add(DawLanePreviewInsert(lane,config));}
        reporter.report(((i+1)*95/entries.length).round());
      }
      if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
      s.transport.restorePreviewChain(main,lanes,buses:buses);
    });_message(context,'保存済みFXを試聴接続へ復元しました');
  }catch(e){await _diagnose('saved-fx',e);_message(context,'FX復元: $e');}
  finally{final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}
}
Future<Uint8List> _capturePresetState(DawLiveInsert config,String script,Directory task) async {
  final copy=DawLiveInsert(python:config.python,plugin:config.plugin,name:config.name,parameters:config.parameters,savedState:config.savedState);
  for(final p in copy.parameters){if(config.values.containsKey(p.id))copy.setValue(p,config.value(p));}
  final session=DawLiveEffectSession(copy,allowExportLatency:true);
  try{await session.open(script,task.path);await session.process(Uint8List(2048));return await session.captureState();}finally{await session.close();}
}
Future<DawLiveInsert> _restorePresetState(DawLiveInsert config,Uint8List state,dynamic curve,String script,Directory task,{bool allowLatency=true}) async {
  if(state.isEmpty||state.length>dawStateLimit)throw const FormatException('Plugin state size');
  final input=File('${task.path}/restore.bin');await input.writeAsBytes(state,flush:true);
  final raw=await _run(config.python,['-I','-B',script,'--params-state201',config.plugin,config.name,input.path],task,timeout:const Duration(seconds:30));
  final restored=DawLiveInsert(python:config.python,plugin:config.plugin,name:config.name,savedState:state,parameters:[for(final row in jsonDecode(raw) as List)DawLiveParameter.fromJson(row as Map)]);
  restored.setCurve(_readCurve(restored,curve));
  final test=DawLiveEffectSession(restored,allowExportLatency:allowLatency);try{await test.open(script,task.path);await test.process(Uint8List(2048));}finally{await test.close();}
  return restored;
}
Future<void> _presetAction(BuildContext context,DawLiveInsert config,String action,{DawLanePreviewInsert? lane,DawBusPreviewInsert? bus}) async {
  final s=DockServices.of(context);if(s.transport.running||!s.writable||!_fxAttached(s,config,lane,bus)||s.jobs.get('DAWプリセット')?.active==true)return;
  Directory? work;
  try{
    String? destination;Uint8List? imported;dynamic curve;
    if(action=='save'){
      final location=await getSaveLocation(suggestedName:'${config.label}.avsfx.json',acceptedTypeGroups:[const XTypeGroup(label:'AVS FX preset',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(location==null||!context.mounted)return;destination=location.path;
    }else if(action=='load'){
      final selected=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVS FX preset',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(selected==null||!context.mounted)return;
      if(await selected.length()>_presetLimit)throw const FormatException('Preset size');
      final bytes=await selected.readAsBytes();if(bytes.length>_presetLimit)throw const FormatException('Preset size');
      final doc=jsonDecode(utf8.decode(bytes)) as Map;
      if(doc['schema']!=1||doc['plugin']!=config.plugin||doc['name']!=config.name)throw const FormatException('現在のプラグインとプリセットの識別情報が異なります');
      imported=base64Decode(doc['state'] as String);if(imported.isEmpty||imported.length>dawStateLimit)throw const FormatException('Plugin state size');curve=doc['curve'];
      if(!context.mounted||!await _confirm(context,'プリセットを復元','現在承認済みのプラグインへ状態データを読み込みます。信頼できるプリセットだけを使用してください。\n${config.plugin}'))return;
    }else if(action=='editor'){
      if(!await _confirm(context,'プラグイン専用エディター','独立したネイティブエディターを開きます。閉じた後、状態を検証して反映します。録音・再生中は利用できません。'))return;
    }else{return;}
    if(!context.mounted)return;
    void check(){if(!context.mounted||s.transport.running||!_fxAttached(s,config,lane,bus)||!identical(DockServices.of(context).transport,s.transport))throw StateError('対象または再生状態が変更されました');}
    check();
    await s.jobs.run('DAWプリセット',(reporter) async {
      final jobs=Directory('${(await applicationDataRoot()).path}/daw/jobs');await jobs.create(recursive:true);final task=await jobs.createTemp('fx-preset-');work=task;
      await _stageWorkers(task);final script='${task.path}/Daw367/plugin.py';await _probe(config.python,task);reporter.report(20);
      var state=imported??await _capturePresetState(config,script,task);
      if(action=='editor'){
        final initial=File('${task.path}/initial.bin'),output=File('${task.path}/edited.bin');await initial.writeAsBytes(state,flush:true);
        await _run(config.python,['-I','-B',script,'--editor-state395',config.plugin,config.name,initial.path,output.path],task);
        if(await output.length()>dawStateLimit)throw const FormatException('Plugin state size');state=await output.readAsBytes();
      }
      reporter.report(65);check();
      if(action=='save'){
        final doc={'schema':1,'plugin':config.plugin,'name':config.name,'state':base64Encode(state),'curve':_curveJson(config.curve)};
        final data=Uint8List.fromList(utf8.encode(jsonEncode(doc)));if(data.length>_presetLimit)throw const FormatException('Preset size');
        await XFile.fromData(data,name:'preset.avsfx.json',mimeType:'application/json').saveTo(destination!);
      }else{
        final restored=await _restorePresetState(config,state,action=='load'?curve:_curveJson(config.curve),script,task,allowLatency:true);check();if(bus!=null){s.transport.changeBusPreviewInsert(bus,DawBusPreviewInsert(bus.id,bus.graph,restored));}else if(lane==null){s.transport.setMainPreviewInsert(restored);}else{s.transport.changeLanePreviewInsert(lane,DawLanePreviewInsert(lane.lane,restored));}
      }
    });_message(context,action=='save'?'プリセットを保存しました':'プラグイン状態を反映しました');
  }catch(e){await _diagnose('preset',e);_message(context,'プリセット: $e');}
  finally{final task=work;if(task!=null&&await task.exists())await task.delete(recursive:true);}
}

Future<void> _editFxCurve(BuildContext context,DawLiveInsert config,{DawLanePreviewInsert? lane,DawBusPreviewInsert? bus}) async {
  final s=DockServices.of(context);if(s.transport.running||config.parameters.isEmpty||!s.writable||!_fxAttached(s,config,lane,bus))return;
  final current=config.curve;var param=current?.parameter??config.parameters.first;var mode=current?.mode??'linear';
  var points=List<DawFxPoint>.of(current?.points??[DawFxPoint(0,config.value(param))]);
  final frame=(s.transport.tick*48000+s.transport.rate-1)~/s.transport.rate;
  final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:Text(avsFormat822(context,'format.ed5ec5b3d8865b1f',{'v1': (bus?.label ?? lane?.lane ?? "MAIN").toString()})),content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text(avsMessage822(context,'gui.f66eb1f1c6e0cc0e')),
    DropdownButton<DawLiveParameter>(isExpanded:true,value:param,items:[for(final p in config.parameters)DropdownMenuItem(value:p,child:Text(p.name,overflow:TextOverflow.ellipsis))],onChanged:(p){if(p!=null)refresh((){param=p;mode=p.stepped?'step':'linear';points=[DawFxPoint(0,config.value(p))];});}),
    DropdownButton<String>(value:param.stepped?'step':mode,items:[for(final v in param.stepped?['step']:['step','linear','smooth'])DropdownMenuItem(value:v,child:Text({'step':'ステップ','linear':'直線','smooth':'S字'}[v]!))],onChanged:(v){if(v!=null)refresh(()=>mode=v);}),
    for(var i=0;i<points.length;i++)Row(key:ValueKey('${points[i].frame}'),children:[SizedBox(width:86,child:Text('${(points[i].frame/48000).toStringAsFixed(3)} s')),Expanded(child:Slider(value:points[i].value,min:param.minimum,max:param.maximum,onChanged:param.minimum==param.maximum?null:(v)=>refresh(()=>points[i]=DawFxPoint(points[i].frame,param.validate(v))))),Text(points[i].value.toStringAsFixed(3)),IconButton(tooltip:avsMessage822(context,'gui.07a9e0946e90d191'),onPressed:i==0?null:()=>refresh(()=>points.removeAt(i)),icon:const Icon(Icons.close))]),
    TextButton.icon(onPressed:points.length>=32||frame==0||points.any((p)=>p.frame==frame)?null:()=>refresh((){points.add(DawFxPoint(frame,DawFxCurve(param,param.stepped?'step':mode,points).at(frame)));points.sort((a,b)=>a.frame.compareTo(b.frame));}),icon:const Icon(Icons.add),label:Text(avsFormat822(context,'format.98e30a3646005089',{'v1': ((frame / 48000).toStringAsFixed(3)).toString()}))),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.ee6af4b7726a446d'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))])));
  if(result==null||!context.mounted||s.transport.running||!_fxAttached(s,config,lane,bus))return;
  try{config.setCurve(result?DawFxCurve(param,param.stepped?'step':mode,points):null);if(bus!=null){s.transport.changeBusPreviewInsert(bus,bus);}else if(lane==null){s.transport.setMainPreviewInsert(config);}else{s.transport.changeLanePreviewInsert(lane,lane);}_message(context,result?'曲線を設定しました':'曲線を解除しました');}catch(e){_message(context,'曲線: $e');}
}

/// Explicit execution of the old native instrument worker, separate from
/// offline rendering and MAIN effects. No saved project can trigger loading.
Future<void> auditionDawPlugin(BuildContext context,String plugin,Json? score) async {
  final s=DockServices.of(context);if(!dawDesktopRuntimeSupported||s.playing||s.jobs.get('DAW楽器試聴')?.active==true)return;
  var name='',useScore=false;
  final approved=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.99314685df978e8e')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[SelectableText(plugin), Text(avsMessage822(context,'gui.e0d586a5f80878c3')),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.f17a12d52cfbb532')),onChanged:(v)=>name=v.trim()),SwitchListTile(title: Text(avsMessage822(context,'gui.94da096bf7cd6ced')),subtitle: Text(avsMessage822(context,'gui.09520f1d10840104')),value:useScore,onChanged:score==null?null:(v)=>refresh(()=>useScore=v))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.be441ab7fd0c4ea7')))])));
  if(approved!=true||!context.mounted)return;
  Directory? work;DawInstrumentPreview? preview;void Function()? release;
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;
    await s.jobs.run('DAW楽器試聴',(reporter)async{
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('live-instrument-');work=task;
      await _stageWorkers(task);await _probe(exe,task);reporter.report(25);
      DawInstrumentPlan? plan;
      if(useScore){final request=File('${task.path}/score.json'),output='${task.path}/plan.json';await request.writeAsString(jsonEncode(score),flush:true);await _run(exe,['-I','-B','${task.path}/score_bridge.py','plan',request.path,output],task);plan=DawInstrumentPlan.fromJson(jsonDecode(await File(output).readAsString()) as Map);}
      if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
      if(!identical(latest.snapshot,s.snapshot)||latest.playing)throw StateError('プロジェクトまたは再生状態が変更されました');
      release=await s.transport.acquireInstrumentPreview();
      final player=DawInstrumentPreview(DawLiveInsert(python:exe,plugin:plugin,name:name,parameters:[]),plan:plan);preview=player;
      await player.start('${task.path}/Daw367/plugin.py',task.path);reporter.report(60);
      if(!context.mounted)throw StateError('ドックが閉じられました');await showDawInstrumentPreview(context,player,plugin.split(RegExp(r'[/\\]')).last);
      if(player.status.value.startsWith('試聴失敗'))throw StateError(player.status.value);
    });
  }catch(e){await _diagnose('live-instrument',e);_message(context,'楽器試聴: $e');}
  finally{try{await preview?.close();}finally{release?.call();final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}}
}

/// Render an explicitly approved instrument into the existing MIDI placement.
/// Unlike preview-only audition, the resulting immutable Opus source is used
/// by the common Core mixer, including exports. The SMF is retained.
Future<void> freezeDawPlugin(BuildContext context,String plugin,String placement,Json score) async {
  final s=DockServices.of(context);final revision=s.snapshot['revision'];
  if(!dawDesktopRuntimeSupported||!s.writable||s.playing||!s.transfers.editable(placement)||s.jobs.get('DAW楽器レンダー')?.active==true)return;
  final node=s.items('nodes').firstWhere((n)=>n['id']==placement,orElse:()=> <String,dynamic>{});
  final asset=s.items('assets').firstWhere((a)=>a['id']==node['asset']&&a['kind']=='midi',orElse:()=> <String,dynamic>{});
  final source=asset['path'];if(source is! String)return;
  if(jsonEncode(asset['legacy']?['midi_score'])!=jsonEncode(score)){_message(context,'選択譜面が変更されました');return;}
  var name='';
  final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.2a22cb4e89c8da34')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[SelectableText(plugin), Text(avsMessage822(context,'gui.9321bdddb9aeaeeb')),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.f17a12d52cfbb532')),onChanged:(v)=>name=v.trim())])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.981903f1aa4441b8')))]));
  if(approved!=true||!context.mounted)return;
  Directory? work,result;var committed=false;
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;final file=File(source);
    final length=await file.length();if(length<=0||length>16*1024*1024)throw const FormatException('MIDIファイル容量');
    final sourceHash=(await sha256.bind(file.openRead(0,length)).first).toString();
    await s.jobs.run('DAW楽器レンダー',(reporter) async {
      final root=await applicationDataRoot();final jobs=Directory('${root.path}/daw/jobs');await jobs.create(recursive:true);
      final assets=Directory('${root.path}/assets');await assets.create(recursive:true);
      final task=await jobs.createTemp('freeze-');work=task;final dest=await assets.createTemp('daw-instrument-');result=dest;
      await _stageWorkers(task);await _probe(exe,task);reporter.report(15);
      final data=File('${task.path}/score.json'),plan='${task.path}/plan.json',wav='${task.path}/render.wav',opus='${dest.path}/render.opus';
      await data.writeAsString(jsonEncode(score),flush:true);
      await _run(exe,['-I','-B','${task.path}/score_bridge.py','plan',data.path,plan],task);
      await _run(exe,['-I','-B','${task.path}/Daw367/plugin.py','--instrument',plugin,plan,wav,name],task);reporter.report(75);
      await runAudioJob({'op':'convert_opus','source':wav,'path':opus});reporter.report(90);
      if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
      if(!identical(latest.jobs,s.jobs)||latest.focusGeneration!=s.focusGeneration||!latest.writable||latest.playing||latest.snapshot['revision']!=revision||!latest.transfers.editable(placement))throw StateError('編集先が変更されました');
      final label=plugin.split(RegExp(r'[/\\]')).last;
      latest.execute({'op':'set_midi_plugin_render','id':placement,'path':opus,'source_sha256':sourceHash,'label':label,'expected_revision':revision});committed=true;
    });_message(context,'選択MIDIのプラグイン音源を割り当てました');
  }catch(e){await _diagnose('instrument-render',e);_message(context,'楽器レンダー: $e');}
  finally{final w=work,r=result;if(w!=null&&await w.exists())await w.delete(recursive:true);if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}

// Foundation StudioMusicPitch354 / StudioDaw357.PitchScore / Daw364.
// Process the source only, never the mixed timeline. Keep the original asset for Undo.
Future<void> editDawPitch(BuildContext context) async {
  final s=DockServices.of(context);if(!s.writable||s.playing||s.jobs.get('ピッチ編集')?.active==true)return;
  final ids=(s.snapshot['selection'] as List?)??[];if(ids.length!=1)return;
  final node=s.items('nodes').firstWhere((n)=>n['id']==ids.single,orElse:()=> <String,dynamic>{});
  final asset=s.items('assets').firstWhere((a)=>a['id']==node['asset']&&a['kind']=='audio',orElse:()=> <String,dynamic>{});
  final source=asset['path'];if(source is! String||node['source_in']!=0||node['parent']!=null||!s.transfers.editable(ids.single as String)){_message(context,'未トリム・未ロックの音声配置を1件選択してください');return;}
  final revision=s.snapshot['revision'];Directory? work,result;var committed=false;
  try{
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;
    final lib=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'Rubber Band R3',extensions:['dll','so','2','dylib'])]);if(lib==null||!context.mounted)return;
    if(!await _confirm(context,'音声ピッチ・フォルマント編集','信頼済みのRubber Band R3ライブラリをロードします。\n${lib.path}\n旧版の単旋律解析・補正を使用します（最大60秒）。多声分離や時間伸縮は行いません。元音声は保持されます。'))return;
    await s.jobs.run('ピッチ編集',(reporter) async {
      final root=await applicationDataRoot();final jobs=Directory('${root.path}/daw/jobs');await jobs.create(recursive:true);final task=await jobs.createTemp('pitch-');work=task;
      final input='${task.path}/source.wav',output='${task.path}/corrected.wav',analysis='${task.path}/analysis.json';
      final receipt=await runAudioJob({'op':'prepare_daw_pitch','source':source,'path':input});reporter.report(15);
      await _stageWorkers(task);await _run(exe,['-I','-B','${task.path}/Daw364/analysis.py',input,analysis],task,timeout:const Duration(minutes:2));reporter.report(40);
      final parsed=jsonDecode(await File(analysis).readAsString()) as Json;final notes=(parsed['notes'] as List).cast<Json>();if(notes.isEmpty)throw StateError('単旋律の有声音を検出できませんでした');
      if(!context.mounted)throw StateError('ドックが閉じられました');
      final edits=await showDialog<List<Json>>(context:context,builder:(_)=>_DawPitchDialog(notes:notes,duration:(parsed['duration'] as num).toDouble()));
      if(edits==null)return;if(!context.mounted)throw StateError('ドックが閉じられました');
      final request=File('${task.path}/request.json');await request.writeAsString(jsonEncode(edits),flush:true);
      await _run(exe,['-I','-B','${task.path}/Daw364/pitch.py',input,output,request.path,lib.path],task,timeout:const Duration(minutes:4));reporter.report(75);
      final assets=Directory('${root.path}/assets');await assets.create(recursive:true);final dest=await assets.createTemp('daw-pitch-');result=dest;final opus='${dest.path}/corrected.opus';await runAudioJob({'op':'convert_opus','source':output,'path':opus});
      if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
      if(!identical(latest.jobs,s.jobs)||latest.focusGeneration!=s.focusGeneration||!latest.writable||latest.playing||latest.snapshot['revision']!=revision)throw StateError('加工中に編集先が変更されました');
      latest.execute({'op':'replace_daw_pitch','id':ids.single,'path':opus,'source_sha256':receipt['source_sha256'],'expected_revision':revision});committed=true;
    });if(committed)_message(context,'選択音声を補正しました。Undoで元に戻せます');
  }catch(e){await _diagnose('pitch',e);_message(context,'ピッチ編集: $e');}
  finally{final w=work,r=result;if(w!=null&&await w.exists())await w.delete(recursive:true);if(!committed&&r!=null&&await r.exists())await r.delete(recursive:true);}
}
class _DawPitchDialog extends StatefulWidget{
  const _DawPitchDialog({required this.notes,required this.duration});final List<Json> notes;final double duration;
  @override State<_DawPitchDialog> createState()=>_DawPitchDialogState();
}
class _DawPitchDialogState extends State<_DawPitchDialog>{
  late final List<double> shift=List.filled(widget.notes.length,0.0),formant=List.filled(widget.notes.length,0.0);
  int selected=0;double amount=100;bool draggingNote=false;
  String label(int i){final n=widget.notes[i];return '${n['note']}  ·  ${(n['start'] as num).toStringAsFixed(2)}–${(n['end'] as num).toStringAsFixed(2)} s';}
  @override Widget build(BuildContext context){final n=widget.notes[selected],c=Theme.of(context).colorScheme;
    return AlertDialog(title: Text(avsMessage822(context,'gui.df8c47492c6bb22d')),content:SizedBox(width:620,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text(avsMessage822(context,'gui.716ea068e5a00f3d')),
      LayoutBuilder(builder:(ctx,box){final width=box.maxWidth;return GestureDetector(onTapDown:(d){final i=hit(d.localPosition.dx,width);if(i>=0)setState(()=>selected=i);},onVerticalDragStart:(d){final i=hit(d.localPosition.dx,width);draggingNote=i>=0;if(draggingNote)setState(()=>selected=i);},onVerticalDragUpdate:(d){if(draggingNote)setState(()=>shift[selected]=(shift[selected]-d.delta.dy/8).clamp(-12.0,12.0).toDouble());},onVerticalDragEnd:(_)=>draggingNote=false,onVerticalDragCancel:()=>draggingNote=false,child:SizedBox(height:180,width:width,child:CustomPaint(painter:_DawPitchPainter(widget.notes,shift.toList(),widget.duration,selected,c))));}),
      DropdownButton<int>(isExpanded:true,value:selected,items:[for(var i=0;i<widget.notes.length;i++)DropdownMenuItem(value:i,child:Text(label(i),overflow:TextOverflow.ellipsis))],onChanged:(i){if(i!=null)setState(()=>selected=i);}),
      Text(avsFormat822(context,'format.6abffed6db0ab8b9',{'v1': (n['note']).toString(), 'v2': (shift[selected].toStringAsFixed(1)).toString()})),Slider(min:-12,max:12,divisions:48,value:shift[selected],onChanged:(v)=>setState(()=>shift[selected]=v)),
      Text(avsFormat822(context,'format.6aa869599390fbdb',{'v1': (formant[selected].toStringAsFixed(1)).toString()})),Slider(min:-12,max:12,divisions:48,value:formant[selected],onChanged:(v)=>setState(()=>formant[selected]=v)),
      Text(avsFormat822(context,'format.949b72ef2b1266d1',{'v1': (amount.round()).toString()})),Slider(min:0,max:100,value:amount,onChanged:(v)=>setState(()=>amount=v)),
      TextButton(onPressed:()=>setState((){shift.fillRange(0,shift.length,0);formant.fillRange(0,formant.length,0);}),child: Text(avsMessage822(context,'gui.a7961b92cfa0ca0e'))),
    ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:shift.every((x)=>x==0||amount==0)&&formant.every((x)=>x==0)?null:()=>Navigator.pop(context,[for(var i=0;i<widget.notes.length;i++)if(shift[i]*amount!=0||formant[i]!=0)<String,dynamic>{'start':widget.notes[i]['start'],'end':widget.notes[i]['end'],'pitch':shift[i]*amount/100,'formant':formant[i]}]),child: Text(avsMessage822(context,'gui.fc0367f8afe2275e')))]);
  }
  int hit(double x,double width){if(width<=0)return -1;final at=x/width*widget.duration;return widget.notes.indexWhere((n)=>at>=(n['start'] as num)&&at<=(n['end'] as num));}
}
class _DawPitchPainter extends CustomPainter{
  _DawPitchPainter(this.notes,this.shift,this.duration,this.selected,this.colors);final List<Json> notes;final List<double> shift;final double duration;final int selected;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){canvas.clipRect(Offset.zero&size);canvas.drawRect(Offset.zero&size,Paint()..color=colors.surfaceContainerHighest);final center=(notes[selected]['note'] as num).toDouble();double y(double note)=>size.height/2-(note-center)*8;
    for(var i=-12;i<=12;i++){final h=y(center+i);canvas.drawLine(Offset(0,h),Offset(size.width,h),Paint()..color=colors.outlineVariant..strokeWidth=.5);}
    for(var i=0;i<notes.length;i++){final n=notes[i];final x=(n['start'] as num)/duration*size.width, end=(n['end'] as num)/duration*size.width,pitch=(n['note'] as num).toDouble();canvas.drawRect(Rect.fromLTRB(x,y(pitch)-3,end,y(pitch)+3),Paint()..color=colors.outline);canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x,y(pitch+shift[i])-4,end,y(pitch+shift[i])+4),const Radius.circular(2)),Paint()..color=i==selected?colors.primary:colors.tertiary);}
  }
  @override bool shouldRepaint(covariant _DawPitchPainter oldDelegate)=>true;
}

/// Explicit session approval: reuse the legacy 399 instrument worker and score
/// bridge. Probe the binary before changing any transport routing.
Future<void> chooseDawTimelineInstrument(BuildContext context,String plugin,String placement,Json score)async{
  final s=DockServices.of(context);if(!dawDesktopRuntimeSupported||!s.writable||s.playing||!s.transfers.editable(placement)||s.jobs.get('DAWライブ楽器')?.active==true)return;
  Directory? work;
  try{
    final (_,asset)=DawTimelineInstrument.target(s.project,placement);
    if(jsonEncode(asset['legacy']['midi_score'])!=jsonEncode(score))throw StateError('選択譜面が変更されました');
    var name='';
    final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.89dd816fc8dd7727')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[SelectableText(plugin), Text(avsMessage822(context,'gui.912e9911c08be210')),TextField(decoration: InputDecoration(labelText:avsMessage822(context,'gui.f17a12d52cfbb532')),onChanged:(v)=>name=v.trim())])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1234d62dde41cc0a')))]));
    if(approved!=true||!context.mounted)return;
    final exe=await _ensureDawPython(context);if(exe==null||!context.mounted)return;
    await s.jobs.run('DAWライブ楽器',(reporter)async{
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('timeline-instrument-');work=task;
      await _stageWorkers(task);await _probe(exe,task);reporter.report(25);
      final source=File(asset['path'] as String),length=await File(asset['path'] as String).length();if(length<=0||length>16*1024*1024)throw StateError('MIDIファイルサイズ');
      final hash=sha256.convert(await source.readAsBytes()).toString();
      final request=File('${task.path}/score.json'),output='${task.path}/plan.json';await request.writeAsString(jsonEncode(score),flush:true);
      await _run(exe,['-I','-B','${task.path}/score_bridge.py','plan',request.path,output],task);
      final config=DawLiveInsert(python:exe,plugin:plugin,name:name,parameters:[]);
      var binding=DawTimelineInstrument(s.project,placement,config,jsonDecode(await File(output).readAsString()) as Map,hash);
      final script='${task.path}/Daw367/plugin.py';
      final state=await _probeInstrumentState(config,script,task,capture:true);
      if(state!=null){binding=binding.withState(s.project,state);await _probeInstrumentState(binding.config,script,task);}
      await binding.verifySource(s.project);reporter.report(90);
      if(!context.mounted)throw StateError('ドックが閉じられました');final latest=DockServices.of(context);
      if(!identical(latest.snapshot,s.snapshot)||latest.playing||!latest.writable)throw StateError('プロジェクトまたは再生状態が変更されました');
      latest.transport.setTimelineInstrument(binding);
    });_message(context,'通常再生のライブ楽器を接続しました');
  }catch(e){await _diagnose('timeline-instrument',e);_message(context,'ライブ楽器: $e');}
  finally{final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}
}

void storeDawTimelineInstruments(BuildContext context,{bool clear=false}){
  final s=DockServices.of(context);if(!s.writable||s.transport.running)return;
  try{
    final entries=<Json>[if(!clear)for(final instrument in s.transport.timelineInstruments)instrument.savedEntry(s.project)];
    s.execute({'op':'set_daw_saved_instruments','entries':entries,'expected_revision':s.snapshot['revision']});
    _message(context,clear?'保存済みライブ楽器設定を削除しました（現在の接続は維持）':'ライブ楽器設定を記録しました。プロジェクトを保存してください');
  }catch(e){_message(context,'ライブ楽器設定保存: $e');}
}
Future<void> restoreDawTimelineInstruments(BuildContext context)async{
  final s=DockServices.of(context),entries=savedDawInstruments(DockServices.of(context).project);
  if(!dawDesktopRuntimeSupported||!s.writable||s.transport.running||entries.isEmpty||s.jobs.get('DAW楽器復元')?.active==true)return;
  final previous=s.transport.timelineInstruments,fx=s.transport.lanePreviewInserts;
  bool current(){if(!context.mounted)return false;final now=DockServices.of(context);return identical(now.snapshot,s.snapshot)&&identical(now.transport,s.transport)&&now.writable&&!now.transport.running&&identical(now.transport.timelineInstruments,previous)&&identical(now.transport.lanePreviewInserts,fx);}
  Directory? work;
  try{
    // Validate metadata and current scores before asking to execute any binary.
    for(final e in entries){final (_,asset)=DawTimelineInstrument.target(s.project,e['placement'] as String);if(dawInstrumentScoreHash(asset)!=e['score_hash'])throw StateError('保存後に譜面が変更されました。ライブ楽器を再接続して記録してください');decodeDawInstrumentState(e);}
    final approved=await _confirm(context,'保存済みライブ楽器を復元','以下のネイティブプラグインを実行します。すべて信頼できる場合だけ承認してください。全件の検査が成功した場合のみ現在の接続を置き換えます。\n'+entries.map((e)=>"${e['placement']}: ${e['plugin']} (${e['name']})").join('\n'));
    if(!approved||!current())return;
    final exe=await _privatePython();
    await s.jobs.run('DAW楽器復元',(reporter)async{
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('saved-instruments-');work=task;
      await _stageWorkers(task);await _probe(exe,task);
      final restored=<DawTimelineInstrument>[];
      for(var i=0;i<entries.length;i++){
        if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
        final e=entries[i],placement=e['placement'] as String,plugin=e['plugin'] as String,name=e['name'] as String;
        final (_,asset)=DawTimelineInstrument.target(s.project,placement);
        if(dawInstrumentScoreHash(asset)!=e['score_hash'])throw StateError('保存済み譜面と一致しません');
        final kind=await FileSystemEntity.type(plugin);if(kind!=FileSystemEntityType.file&&kind!=FileSystemEntityType.directory)throw StateError('プラグインが見つかりません: $plugin');
        final request=File('${task.path}/score-$i.json'),output='${task.path}/plan-$i.json';
        await request.writeAsString(jsonEncode(asset['legacy']['midi_score']),flush:true);
        await _run(exe,['-I','-B','${task.path}/score_bridge.py','plan',request.path,output],task);
        final config=DawLiveInsert(python:exe,plugin:plugin,name:name,parameters:[],savedState:decodeDawInstrumentState(e));
        final binding=DawTimelineInstrument(s.project,placement,config,jsonDecode(await File(output).readAsString()) as Map,e['source_hash'] as String);
        await binding.verifySource(s.project);
        if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
        await _probeInstrumentState(config,'${task.path}/Daw367/plugin.py',task);
        restored.add(binding);reporter.report(((i+1)*95/entries.length).round());
      }
      if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
      requireSavedDawInstruments(s.project,restored);
      s.transport.restoreTimelineInstruments(restored);
    });_message(context,'保存済みライブ楽器を復元しました');
  }catch(e){await _diagnose('saved-instruments',e);_message(context,'ライブ楽器復元: $e');}
  finally{final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}
}

/// A fresh, silent worker captures the initial preset, not running voice state.
/// The exact stored bytes are loaded by every subsequent play/export instance.
Future<Uint8List?> _probeInstrumentState(DawLiveInsert config,String script,Directory task,{bool capture=false})async{
  final session=DawLiveEffectSession(config,instrument:true,allowTimelineInstrumentLatency:true);
  try{
    await session.open(script,task.path);
    if(config.hasSavedState&&!session.supportsState)throw StateError('楽器の状態復元機能がありません');
    final state=capture&&session.supportsState?await session.captureState():null;
    await session.processNotes([]);return state;
  }finally{await session.close();}
}

/// Legacy --editor-instrument-state399 edits a separate native instance. Never
/// touch the active binding before validation; cancel/failure leaves it intact.
Future<void> editDawTimelineInstrument(BuildContext context,DawTimelineInstrument binding)async{
  final s=DockServices.of(context),previous=DockServices.of(context).transport.timelineInstruments;
  if(!dawDesktopRuntimeSupported||!s.writable||s.transport.running||!previous.contains(binding)||s.jobs.get('DAW楽器音色')?.active==true)return;
  bool current(){if(!context.mounted)return false;final now=DockServices.of(context);return identical(now.snapshot,s.snapshot)&&identical(now.transport,s.transport)&&identical(now.transport.timelineInstruments,previous)&&now.writable&&!now.transport.running&&now.transfers.editable(binding.placement);}
  Directory? work;
  try{
    binding.window(s.project,0,false);
    if(!await _confirm(context,'ライブ楽器の専用GUI','独立したネイティブエディターを開きます。信頼できる楽器のみ承認してください。エディターを閉じると検証後に音色を反映します。変更後はミキサーからプロジェクトに再記録してください。\n${binding.config.plugin}')||!current())return;
    await s.jobs.run('DAW楽器音色',(reporter)async{
      final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);final task=await root.createTemp('instrument-state-');work=task;
      await _stageWorkers(task);await _probe(binding.config.python,task);await binding.verifySource(s.project);
      if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
      final script='${task.path}/Daw367/plugin.py';
      final initial=binding.config.savedState??await _probeInstrumentState(binding.config,script,task,capture:true);
      if(initial==null)throw UnsupportedError('楽器内部状態の保存に対応していません');
      final input=File('${task.path}/initial.bin'),output=File('${task.path}/edited.bin');await input.writeAsBytes(initial,flush:true);
      await _run(binding.config.python,['-I','-B',script,'--editor-instrument-state399',binding.config.plugin,binding.config.name,input.path,output.path],task);
      final length=await output.length();if(length<=0||length>dawStateLimit)throw const FormatException('Instrument state size');
      final candidate=binding.withState(s.project,await output.readAsBytes());
      await _probeInstrumentState(candidate.config,script,task);await candidate.verifySource(s.project);
      if(!current())throw StateError('対象プロジェクトまたは接続が変更されました');
      s.transport.restoreTimelineInstruments([for(final item in previous)identical(item,binding)?candidate:item]);reporter.report(100);
    });_message(context,'楽器音色を反映しました。プロジェクトに再記録してください');
  }catch(e){await _diagnose('instrument-state',e);_message(context,'楽器音色: $e');}
  finally{final w=work;if(w!=null&&await w.exists())await w.delete(recursive:true);}
}


// 585: ordinary MIDI instruments use the same verified speech/UTAU installers
// and immutable placement-local Opus bindings as external instrument renders.
const _tetoSource585='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip';
const _tetoTerms585='https://kasaneteto.jp/guideline/voice.html';
Future<File> _vocalSettings585(String provider)async{
 if(!['VOICEVOX','AivisSpeech'].contains(provider))throw ArgumentError('歌唱音源');
 return File('${(await applicationDataRoot()).path}/daw/vocal-$provider.json');
}
Future<SpeechVoice?> _readVocalVoice585(String provider)async{
 final f=await _vocalSettings585(provider);if(!await f.exists()||await f.length()>4096)return null;
 final m=jsonDecode(await f.readAsString());if(m is! Map||m['id'] is! int||m['name'] is! String||m['provider']!=provider)return null;
 if((m['id'] as int)<0||(m['id'] as int)>0xffffffff)return null;
 return SpeechVoice(provider,m['id'] as int,m['name'] as String,native592:provider=='VOICEVOX'&&m['native592']==true);
}
Future<_VocalBundle?> _tetoBundle585(BuildContext context)async{
 final rid=environmentLlamaRid;if(rid==null)return null;
 final root=Directory('${(await applicationDataRoot()).path}/ai-runtime/openutau/$rid');
 var verified=await officialTetoBundle948(root,rid);
 if(verified==null){if(!context.mounted||!await setupOpenUtau(context,teto:true))return null;verified=await officialTetoBundle948(root,rid);}
 return verified==null?null:_VocalBundle(verified.path,verified.sha);
}
Future<bool> _prepareTeto585(BuildContext context)async{
 if(mobileOpenUtauAvailable){try{await mobileTetoBankDigest();return true;}catch(_){return context.mounted&&await setupMobileTetoBank(context,forHost:true);}}
 if(!dawDesktopRuntimeSupported)throw UnsupportedError('このOSのOpenUtau歌唱ホストは未接続です');
 return await _tetoBundle585(context)!=null;
}
Future<List<SpeechVoice>> _voicevoxChoices592(String provider)async{
 final catalogue=InstalledVoicevox();try{
  final talk=parseSpeechVoices(provider,jsonDecode(utf8.decode(await catalogue.execute('voices'))));
  final raw=jsonDecode(utf8.decode(await catalogue.singingVoices592()));
  if(raw is! List||raw.length>4096)throw const FormatException('歌唱スタイル一覧不正');
  final seen=<int>{};final singers=<SpeechVoice>[];
  for(final row in raw){if(row is! Map||row['id'] is! int||row['id']<0||row['id']>2147483647||row['name'] is! String||row['name'].toString().runes.length>240||!seen.add(row['id'] as int))throw const FormatException('歌唱スタイル不正');singers.add(SpeechVoice('VOICEVOX',row['id'] as int,'${row['name']}（歌唱専用）',native592:true));}
  return [...singers,...talk];
 }finally{catalogue.cancel();}
}
Json _voiceModel592(SpeechVoice v)=>{'provider':v.provider,'id':v.id,'name':v.name,'native592':v.native592};
SpeechVoice? _clipVoice592(Json asset,String provider){final m=asset['legacy']?['midi_voice_model592'];if(m==null)return null;if(m is! Map||m['provider']!=provider||m['id'] is! int||m['name'] is! String||m['native592'] is! bool)throw const FormatException('素材の音源設定が不正');return SpeechVoice(provider,m['id'] as int,m['name'] as String,native592:m['native592']==true);}
Future<SpeechVoice?> _chooseVocalVoice585(BuildContext context,String provider,{bool persist592=true,SpeechVoice? previous592})async{
 late final List<SpeechVoice> voices;
 if(provider=='VOICEVOX'){
  if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return null;}
  voices=await _voicevoxChoices592(provider);
 }else{
  if(!await _ensureAivisScore(context))return null;
  final catalogue=AivisScoreClient();try{voices=await catalogue.voices();}finally{await catalogue.close();}
 }
 if(!context.mounted)return null;
 final previous=previous592??await _readVocalVoice585(provider);if(!context.mounted)return null;
 final selected=await showDialog<SpeechVoice>(context:context,builder:(ctx)=>_VocalVoicePicker591(provider:provider,voices:voices,selectedId:previous?.id));
 if(selected==null)return null;if(persist592){final file=await _vocalSettings585(provider);await file.parent.create(recursive:true);await file.writeAsString(jsonEncode(_voiceModel592(selected)),flush:true);}return selected;
}
class _VocalVoicePicker591 extends StatefulWidget {
 const _VocalVoicePicker591({required this.provider,required this.voices,required this.selectedId});
 final String provider;final List<SpeechVoice> voices;final int? selectedId;
 @override State<_VocalVoicePicker591> createState()=>_VocalVoicePicker591State();
}
class _VocalVoicePicker591State extends State<_VocalVoicePicker591>{
 late List<SpeechVoice> voices=List.of(widget.voices);String query='',error='';bool loading=false;
 Future<void> refresh()async{if(!mounted)return;setState((){loading=true;error='';});try{
  late List<SpeechVoice> result;
  if(widget.provider=='VOICEVOX'){result=await _voicevoxChoices592(widget.provider);}
  else{final c=AivisScoreClient();try{result=await c.voices();}finally{await c.close();}}
  if(mounted)setState(()=>voices=result);
 }catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:environmentTasks,builder:(context,_){final enabled=!loading&&environmentTasks.active==null;final visible=voices.where((v)=>v.name.toLowerCase().contains(query.toLowerCase())).toList();return AlertDialog(title:Text(avsFormat822(context,'format.aae0dc0bb9de388a',{'v1': (widget.provider).toString()})),content:SizedBox(width:480,height:440,child:Column(children:[Text(widget.provider=='VOICEVOX'?avsMessage822(context,'gui.864946062611df46'):_aivisScoreTerms,maxLines:4,overflow:TextOverflow.ellipsis),TextField(decoration: InputDecoration(hintText:avsMessage822(context,'gui.940906a58af68c0f'),prefixIcon:Icon(Icons.search)),onChanged:(v)=>setState(()=>query=v)),if(widget.provider=='AivisSpeech'&&aivisHubAvailable591)TextButton.icon(onPressed:enabled?()async{if(await setupBundledAivisHub(context)&&mounted)await refresh();}:null,icon:const Icon(Icons.cloud_download_outlined),label: Text(avsMessage822(context,'gui.f2ede20fd2828114'))),if(widget.provider=='AivisSpeech'&&aivisDesktopHubManager593)TextButton.icon(onPressed:enabled?()async{if(await manageAivisHub593(context)&&mounted)await refresh();}:null,icon:const Icon(Icons.library_music_outlined),label: Text(avsMessage822(context,'gui.be3f256e99de3a94'))),if(loading)const LinearProgressIndicator(),if(error.isNotEmpty)Text(error,maxLines:2,overflow:TextOverflow.ellipsis),Expanded(child:ListView(children:[if(widget.provider=='VOICEVOX')VoicePackCatalog433(query:query,enabled:enabled,onInstalled:refresh),if(visible.isEmpty) ListTile(title:Text(avsMessage822(context,'gui.02529a1d8dd263dc'))),for(final v in visible)ListTile(title:Text(v.name),selected:v.id==widget.selectedId,trailing:v.id==widget.selectedId?const Icon(Icons.check):null,onTap:enabled?()=>Navigator.pop(context,v):null)]))])),actions:[TextButton(onPressed:enabled?refresh:null,child: Text(avsMessage822(context,'gui.a7b4340659f3db38'))),TextButton(onPressed:enabled?()=>Navigator.pop(context):null,child: Text(avsMessage822(context,'gui.68f563da140e772e')))]);});
}
Future<void> configureVocalInstrument585(BuildContext context,String provider)async{
 try{if(provider=='OpenUtau'){if(await _prepareTeto585(context)&&context.mounted)await configureTeto591(context);}else{final selected=await _chooseVocalVoice585(context,provider);if(selected!=null)_message(context,'${selected.name} を歌唱音源に設定しました。既存譜面は歌唱音源を再生成してください。');}}catch(e){_message(context,'歌唱音源: $e');}
}
// Custom banks retain the same digest-keyed model schema as official Teto.
Future<Directory?> _customRoot593()async{final rid=environmentLlamaRid;if(rid==null||!dawDesktopRuntimeSupported)return null;return Directory('${(await applicationDataRoot()).path}/ai-runtime/openutau/$rid/openutau-voices');}
Future<Json?> _customReceipt593(String digest)async{
 if(!RegExp(r'^[0-9a-f]{64}$').hasMatch(digest))return null;final root=await _customRoot593();if(root==null)return null;
 final f=File('${root.path}/$digest/custom593.json');if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await f.length()>1024*1024)return null;
 final m=jsonDecode(await f.readAsString());if(m is! Map<String,dynamic>||m['manifestSha256']!=digest||m['status']!='registry-verified'||m['source'] is! String||m['license'] is! String||m['registry'] is! Map||m['registry']['singers'] is! List||m['registry']['phonemizers'] is! List)return null;
 return m;
}
Future<bool> _importCustom593(BuildContext context)async{
 final file=await openFile(acceptedTypeGroups:const [XTypeGroup(label:'UTAU音源ZIP',extensions:['zip'])]);if(file==null||!context.mounted)return false;
 var source='',license='',encoding='cp932';final approved=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.f48fbc2cbb12a480')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(file.name),TextField(maxLength:1024,decoration: InputDecoration(labelText:avsMessage822(context,'gui.a08465f46ba40282')),onChanged:(v)=>refresh(()=>source=v.trim())),TextField(maxLength:1024,decoration: InputDecoration(labelText:avsMessage822(context,'gui.83f3f598b62ffd4c')),onChanged:(v)=>refresh(()=>license=v.trim())),DropdownButton<String>(value:encoding,items: [DropdownMenuItem(value:'cp932',child:Text(avsMessage822(context,'gui.e216ef781a1300fb'))),DropdownMenuItem(value:'cp437',child:Text(avsMessage822(context,'gui.e7be33d4bf3d0caa')))],onChanged:(v){if(v!=null)refresh(()=>encoding=v);})])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:source.isNotEmpty&&license.isNotEmpty?()=>Navigator.pop(c,true):null,child: Text(avsMessage822(context,'gui.7a548378e9fe80fd')))])));
 return approved==true&&context.mounted&&await setupOpenUtau(context,custom593:{'archive':file.path,'source':source,'license':license,'encoding':encoding});
}
Future<Json?> _chooseCustom593(BuildContext context)async{
 final root=await _customRoot593();if(root==null)return null;
 while(context.mounted){final rows=<Json>[];if(await root.exists()){await for(final entry in root.list(followLinks:false)){if(entry is! Directory)continue;final digest=entry.path.split(Platform.pathSeparator).last;try{final m=await _customReceipt593(digest);if(m!=null)rows.add(m);}catch(_){/* ignore damaged receipt */}}}
 if(!context.mounted)return null;final choice=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.9361e63894bbd6c1')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ListTile(title: Text(avsMessage822(context,'gui.cad0bfb3ac3a3ac6')),onTap:()=>Navigator.pop(c,'teto')),for(final m in rows)ListTile(title:Text((m['registry']['singers'] as List).map((s)=>s['name']).join(' / ')),subtitle:Text(m['source'] as String,maxLines:1,overflow:TextOverflow.ellipsis),onTap:()=>Navigator.pop(c,m['manifestSha256'] as String))]))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton.icon(onPressed:()=>Navigator.pop(c,'import'),icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.6d001d0c3b826174')))]));
 if(choice==null||!context.mounted)return null;if(choice=='import'){if(!await _importCustom593(context))return null;continue;}if(choice=='teto')return <String,dynamic>{};
 final receipt=await _customReceipt593(choice);if(receipt==null||!context.mounted)return null;final reg=receipt['registry'] as Map,singers=(reg['singers'] as List).cast<Map>(),phones=(reg['phonemizers'] as List).cast<String>().toSet().toList();if(singers.isEmpty||phones.isEmpty)throw StateError('音源一覧が空です');
 var singer=singers.first['id'] as String,phone=tetoPhones591(Map<String,dynamic>.from(reg)).firstOrNull??phones.first;
 return showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.1192f68e413f138f')),content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,children:[DropdownButton<String>(isExpanded:true,value:singer,items:[for(final v in singers)DropdownMenuItem(value:v['id'] as String,child:Text(v['name'].toString(),overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>singer=v);}),DropdownButton<String>(isExpanded:true,value:phone,items:[for(final v in phones)DropdownMenuItem(value:v,child:Text(v.split('.').last,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>phone=v);})])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,{'provider':'OpenUtau','digest':choice,'singer':singer,'phonemizer':phone}),child: Text(avsMessage822(context,'gui.e5d546893d247b1f')))])));
 }return null;
}
Json customConfig593(Json model,Json receipt,Json registry){
 if(model['digest']!=receipt['manifestSha256']||!(registry['singers'] as List).any((s)=>s['id']==model['singer'])||!(registry['phonemizers'] as List).contains(model['phonemizer']))throw const FormatException('選択したUTAU音源が見つかりません');
 return {'singer':model['singer'],'phonemizer':model['phonemizer'],'source':receipt['source'],'license':receipt['license']};
}
Future<void> configureClipVocal592(BuildContext context,String id,Json asset)async{
 final s=DockServices.of(context),revision=s.snapshot['revision'],epoch=s.raster?.controls.projectEpoch,provider=asset['legacy']?['midi_voice_provider'];
 if(!['OpenUtau','VOICEVOX','AivisSpeech'].contains(provider))return;
 try{
  final action=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.cfe250d13896976f')),content:Text((asset['legacy']?['midi_voice_model592']?['name']??asset['legacy']?['midi_voice_model592']?['singer'])?.toString()??avsMessage822(context,'gui.c1f582893b6d687d')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(c,'reset'),child: Text(avsMessage822(context,'gui.1ed472e5d8886ff4'))),FilledButton(onPressed:()=>Navigator.pop(c,'choose'),child: Text(avsMessage822(context,'gui.a21c30a4c117c2d6')))]));
  if(action==null||!context.mounted)return;
  Json? model;if(action=='choose'){
   if(provider=='OpenUtau'){
    final customRoot=await _customRoot593();if(!context.mounted)return;final custom=customRoot!=null?await _chooseCustom593(context):<String,dynamic>{};if(custom==null||!context.mounted)return;
    if(custom.isNotEmpty){model=custom;}else{
     if(!await _prepareTeto585(context)||!context.mounted)return;
     final prior=asset['legacy']?['midi_voice_model592'];var chosen=false;
     await configureTeto591(context,clipPreference592:prior is Map?Map<String,dynamic>.from(prior):null,onClip592:(v){chosen=true;model=v.isEmpty?null:{...v,'provider':'OpenUtau'};});if(!chosen)return;
    }
   }else{final v=await _chooseVocalVoice585(context,provider as String,persist592:false,previous592:_clipVoice592(asset,provider));if(v==null)return;model=_voiceModel592(v);}
  }
  if(!context.mounted)return;final now=DockServices.of(context);
  if(!now.writable||now.playing||now.snapshot['revision']!=revision||now.raster?.controls.projectEpoch!=epoch||!now.transfers.editable(id))throw StateError('編集中に譜面が変更されました');
  now.execute({'op':'set_midi_voice_model592','id':id,'model':model,'expected_revision':revision});
 }catch(e){if(context.mounted)_message(context,'歌唱音源: $e');}
}
List<Map> tetoSingers591(Json registry){
 final all=(registry['singers'] as List).cast<Map>(),matched=all.where((s)=>s['name'].toString().contains('重音テト')||s['name'].toString().toLowerCase().contains('teto')).toList();
 final singers=matched.isEmpty&&all.length==1?all.toList():matched;if(singers.isEmpty)throw StateError('公式重音テト音源が見つかりません');
 singers.sort((a,b){int rank(Map s)=>s['name'].toString().contains('通常')?0:1;final r=rank(a).compareTo(rank(b));return r!=0?r:a['id'].toString().compareTo(b['id'].toString());});return singers;
}
List<String> tetoPhones591(Json registry){
 final phones=(registry['phonemizers'] as List).map((v)=>v is Map?v['id'].toString():v.toString()).toList();
 return [for(final name in ['JapaneseVCVPhonemizer','JapanesePresampPhonemizer','JapaneseCVVCPhonemizer','JapaneseCVPhonemizer'])...phones.where((p)=>p.endsWith('.$name'))].toSet().toList();
}
Json tetoConfig585(Json registry,{Json? preference}){
 final singers=tetoSingers591(registry),phones=tetoPhones591(registry);
 if(phones.isEmpty)throw StateError('日本語Phonemizerがありません');
 final singer=singers.where((s)=>s['id']==preference?['singer']).firstOrNull??singers.first;
 final phone=phones.where((p)=>p==preference?['phonemizer']).firstOrNull??phones.first;
 return {'singer':singer['id'],'phonemizer':phone,'source':_tetoSource585,'license':_tetoTerms585};
}
Future<File> _tetoPreferenceFile591()async=>File('${(await applicationDataRoot()).path}/daw/vocal-OpenUtau.json');
Future<Json?> _tetoPreference591(String digest)async{
 try{final f=await _tetoPreferenceFile591();if(!await f.exists()||await f.length()>4096)return null;final m=jsonDecode(await f.readAsString());if(m is Map<String,dynamic>&&m['digest']==digest&&m['singer'] is String&&m['phonemizer'] is String)return m;}catch(_){/* Older or damaged preferences fall back to official defaults. */}return null;
}
Future<void> configureTeto591(BuildContext context,{Json? clipPreference592,ValueChanged<Json>? onClip592})async{
 late Json registry;late String digest;
 if(mobileOpenUtauAvailable){final session=MobileOpenUtauSession();await session.run((root,r,d)async{registry=r;digest=d;},(_){});}
 else{final b=await _tetoBundle585(context);if(b==null||!context.mounted)return;final python=await _ensureDawPython(context);if(python==null||!context.mounted)return;final dir=await Directory.systemTemp.createTemp('avs-teto-model-');try{
  await _stageWorkers(dir);
  for(final entry in ['openutau_admission.py','inference_budget.py']){final path=entry=='openutau_admission.py'?'assets/daw_runtime/$entry':'assets/environment/$entry';await File('${dir.path}/$entry').writeAsString(await rootBundle.loadString(path),flush:true);}
  final script='${dir.path}/openutau_admission.py',list='${dir.path}/list',cache='${(await applicationDataRoot()).path}/daw/openutau-cache589';
  await runOpenUtauAdmission(b.path,b.sha,render:false,run:()=>_run(python,['-I','-B',script,'openutau-list',b.path,list,'--runtime',b.path,'--sha256',b.sha,'--cache',cache],dir));registry=(jsonDecode(await File('$list/receipt.json').readAsString()) as Json)['registry'] as Json;digest=b.sha;
 }finally{await dir.delete(recursive:true);}}
 final singers=tetoSingers591(registry),phones=tetoPhones591(registry),current=tetoConfig585(registry,preference:clipPreference592?['digest']==digest?clipPreference592:await _tetoPreference591(digest));if(!context.mounted)return;
 var singer=current['singer'] as String,phone=current['phonemizer'] as String;
 final result=await showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title: Text(avsMessage822(context,'gui.764873c6a5961970')),content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.d99790fe7b39c394')),DropdownButton<String>(isExpanded:true,value:singer,items:[for(final v in singers)DropdownMenuItem(value:v['id'] as String,child:Text(v['name'].toString(),overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>singer=v);}),DropdownButton<String>(isExpanded:true,value:phone,items:[for(final v in phones)DropdownMenuItem(value:v,child:Text(v.split('.').last,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)refresh(()=>phone=v);})])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(ctx,<String,dynamic>{}),child: Text(avsMessage822(context,'gui.8f397e154111a6b9'))),FilledButton(onPressed:()=>Navigator.pop(ctx,{'digest':digest,'singer':singer,'phonemizer':phone}),child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))])));
 if(result==null)return;if(onClip592!=null){onClip592(result);return;}final f=await _tetoPreferenceFile591();await f.parent.create(recursive:true);await f.writeAsString(jsonEncode(result),flush:true);if(context.mounted)_message(context,'歌唱音源を設定しました。既存譜面は再生成してください。');
}
Json tetoClipConfig592(Json config,Json registry,Json asset,String digest){
 final raw=asset['legacy']?['midi_voice_model592'];if(raw==null)return config;
 if(raw is! Map||raw['provider']!='OpenUtau'||raw['digest']!=digest)throw const FormatException('素材のOpenUtau音源が現在の導入音源と一致しません。音源設定を確認してください');
 final next=tetoConfig585(registry,preference:Map<String,dynamic>.from(raw));
 if(next['singer']!=raw['singer']||next['phonemizer']!=raw['phonemizer'])throw const FormatException('素材の歌手・音素解析器が見つかりません');return next;
}
// Preserve the full SMF source duration (including trailing rests) for the
// existing freeze contract. PCM16 only; no synthesis or resampling here.
Uint8List padVocalWave585(Uint8List wav,double seconds,{bool forceStereo=false}){
 if(!seconds.isFinite||seconds<=0||seconds>180||wav.length<44||wav.length>32*1024*1024)throw const FormatException('歌唱WAVの範囲');
 final d=ByteData.sublistView(wav);String tag(int at)=>ascii.decode(wav.sublist(at,at+4));
 if(tag(0)!='RIFF'||tag(8)!='WAVE'||d.getUint32(4,Endian.little)+8!=wav.length)throw const FormatException('歌唱WAVの形式');
 int? fmt,data,length;var at=12;
 while(at+8<=wav.length){final n=d.getUint32(at+4,Endian.little),start=at+8;if(n>wav.length-start||start+n+n%2>wav.length)throw const FormatException('歌唱WAV切断');if(tag(at)=='fmt '){if(fmt!=null||n<16)throw const FormatException('歌唱WAV fmt');fmt=start;}if(tag(at)=='data'){if(data!=null)throw const FormatException('歌唱WAV data');data=start;length=n;}at=start+n+n%2;}
 if(at!=wav.length||fmt==null||data==null||length==null)throw const FormatException('歌唱WAV構造');
 final channels=d.getUint16(fmt+2,Endian.little),rate=d.getUint32(fmt+4,Endian.little),block=channels*2;
 if(d.getUint16(fmt,Endian.little)!=1||d.getUint16(fmt+14,Endian.little)!=16||channels<1||channels>2||rate<8000||rate>48000||length==0||length%block!=0)throw const FormatException('歌唱WAVはPCM16に対応');
 final outChannels=forceStereo?2:channels,outBlock=outChannels*2;
 final frames=math.max(length~/block,(seconds*rate).ceil()+rate~/20),bytes=frames*outBlock;if(bytes>32*1024*1024)throw const FormatException('歌唱WAV容量');
 final out=Uint8List(44+bytes),b=ByteData.sublistView(out);void str(int i,String v)=>out.setRange(i,i+4,ascii.encode(v));str(0,'RIFF');b.setUint32(4,out.length-8,Endian.little);str(8,'WAVE');str(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,outChannels,Endian.little);b.setUint32(24,rate,Endian.little);b.setUint32(28,rate*outBlock,Endian.little);b.setUint16(32,outBlock,Endian.little);b.setUint16(34,16,Endian.little);str(36,'data');b.setUint32(40,bytes,Endian.little);
 if(outChannels==channels){out.setRange(44,44+length,wav,data);}else{for(var i=0;i<length~/2;i++){final sample=d.getInt16(data+i*2,Endian.little);b.setInt16(44+i*4,sample,Endian.little);b.setInt16(46+i*4,sample,Endian.little);}}return out;
}
// Keep the closure in a top-level function: the job's BuildContext, reporter,
// transport, Futures and native handles must never enter an isolate message.
Future<Json> _padVocalWorker585(Uint8List wav,double seconds,String path)=>Isolate.run(() async {
 final padded=padVocalWave585(wav,seconds,forceStereo:true);
 if(!Uint8List.sublistView(padded,44).any((v)=>v!=0))throw StateError('歌唱エンジンの出力が無音です。生成を反映しません');
 final envelope=vocalPeaks587(padded);
 await File(path).writeAsBytes(padded,flush:true);
 return envelope;
});
Future<Json> finishVocalAudio594(Uint8List wav,double seconds,String path)=>_padVocalWorker585(wav,seconds,path);
double vocalScoreSeconds585(Json score){final end=score['end'] as int,ppq=score['ppq'] as int;var at=0,us=500000;double seconds=0;for(final t in (score['tempos'] as List).cast<Json>()){final tick=t['tick'] as int;if(tick>end)break;seconds+=(tick-at)*us/1000000/ppq;at=tick;us=t['us'] as int;}return seconds+(end-at)*us/1000000/ppq;}
// Keep exactly the two published files. No cleanup runs after binding them.
Future<void> cleanupVocalOutput603(Directory dir)async{
 await for(final item in dir.list(followLinks:false)){
  if(item is File&&const {'render.opus','vocal-receipt.json'}.contains(item.uri.pathSegments.last))continue;
  try{await item.delete(recursive:true);}catch(e){await _diagnose('vocal-cleanup586',e);}
 }
}
Future<bool> vocalReady605(String provider,Json asset)async{
 try{
  if(environmentTasks.active!=null)return false;
  if(provider=='VOICEVOX'||provider=='AivisSpeech'){
   final selected=_clipVoice592(asset,provider)??await _readVocalVoice585(provider);if(selected==null)return false;
   return provider=='VOICEVOX'?await voicevoxInstallPresent():bundledAivisAcousticAvailable?await bundledAivisAcousticPresent():await aivisInstallPresent();
  }
  if(provider=='OpenUtau'){
   if(mobileOpenUtauAvailable){await mobileTetoBankDigest();return true;}
   final rid=environmentLlamaRid;if(rid==null)return false;await _privatePython();
   final model=asset['legacy']?['midi_voice_model592'],digest=model is Map?model['digest']:null;
   if(digest is String&&await _customReceipt593(digest)!=null)return true;
   return await officialTetoBundle948(Directory('${(await applicationDataRoot()).path}/ai-runtime/openutau/$rid'),rid)!=null;
  }
 }catch(_){return false;}return false;
}
Future<String?> _speechIdentity605(String provider)async{
 try{final data=(await applicationDataRoot()).path;
 if(provider=='VOICEVOX'){
  final root=bundledVoiceAvailable?Directory('$data/ai-runtime/voicevox/bundled275'):await voicevoxRuntimeRoot();
  return await speechIdentity605(provider,bundledVoiceAvailable?[root]:[Directory('${root.path}/0.16.4'),Directory('${root.path}/packs433'),Directory('${root.path}/gpu605')]);
 }
 if(bundledAivisAcousticAvailable)return await speechIdentity605(provider,[Directory('$data/ai-runtime/aivis-models/metadata278')]);
 final root=await aivisRuntimeRoot();return await speechIdentity605(provider,[Directory('${root.path}/userdata'),Directory('${root.path}/hub591')],receipts:[File('${root.path}/1.2.0/.avs-receipt.json')]);
 }catch(_){return null;}
}
Future<void> renderVocalInstrument585(BuildContext context,String provider,String placement,Json asset,Json score,{void Function(String)? onNotice,void Function(GeneratedAudio470)? onPreview598,void Function(int,GeneratedAudio470)? onSegment599,bool preflightReady605=false})async{
 final original=DockServices.of(context),epoch=original.raster?.controls.projectEpoch;const job='歌唱楽器の準備・生成';
 if(!original.writable||original.transport.monitoring||!original.transfers.editable(placement)||original.jobs.get(job)?.active==true)return;
 if(original.playing&&!preflightReady605&&!await vocalReady605(provider,asset))return;
 Directory? dest;var committed=false,cancelled=false;void Function()? stop;void check(){if(cancelled)throw const ProductionCancelled();}
 bool current(){if(!context.mounted)return false;final latest=DockServices.of(context);final n=latest.transfers.node(placement),a=latest.items('assets').where((a)=>a['id']==n?['asset']).firstOrNull;return identical(latest.focus,original.focus)&&latest.raster?.controls.projectEpoch==epoch&&latest.project['read_only']!=true&&latest.transfers.editable(placement)&&a?['id']==asset['id']&&a?['path']==asset['path']&&a?['legacy']?['midi_voice_provider']==provider&&a!=null&&vocalModelKey600(a)==vocalModelKey600(asset);}
 void checkTarget(){check();if(!current())throw const ProductionCancelled();}
 final clock605=Stopwatch()..start();int? firstAudio605;
 var previewPublished598=false;
 void publishPreview598(GeneratedAudio470 audio){if(previewPublished598||onPreview598==null||cancelled||!current())return;previewPublished598=true;firstAudio605??=clock605.elapsedMilliseconds;onPreview598(audio);}
 // The two callbacks often receive the same WAV and score. Keep just the
 // most recent normalized result, avoiding a second large copy on the UI isolate.
 Uint8List? recentRaw602;VoiceScore? recentScore602;GeneratedAudio470? recentAudio602;
 GeneratedAudio470 audition602(VoiceScore score,Uint8List raw){
  if(identical(raw,recentRaw602)&&identical(score,recentScore602)&&recentAudio602!=null)return recentAudio602!;
  final audio=vocalAudition598(raw,score,openUtau:provider=='OpenUtau');recentRaw602=raw;recentScore602=score;recentAudio602=audio;return audio;
 }
 void previewPhrase598(VoiceScore score,Uint8List raw){if(previewPublished598||onPreview598==null)return;try{publishPreview598(audition602(score,raw));}catch(_){/* Preview must never fail the full render. */}}
 final published599=<int>{};
 void publishSegment599(int offset,GeneratedAudio470 audio){if(onSegment599==null||cancelled||!current()||!published599.add(offset))return;onSegment599(offset,audio);}
 void previewSegment599(VocalSegment586 p,Uint8List raw){if(onSegment599==null||published599.contains(p.offset))return;try{publishSegment599(p.offset,audition602(p.score,raw));}catch(_){/* Transient playback must not fail the final render. */}}
 Future<void> waitForCommit()async{var reported=false;while(true){checkTarget();final latest=DockServices.of(context);if(latest.writable&&!latest.transport.running&&!latest.transport.monitoring)return;if(!reported){onNotice?.call('歌唱音源の生成完了・再生停止後に自動反映');reported=true;}await Future<void>.delayed(const Duration(milliseconds:250));}}
 try{
  final notes=(score['notes'] as List).cast<Json>();SpeechVoice? voice;_VocalBundle? bundle;String? exe;Json? custom593;
  if(provider=='OpenUtau'){
   final model=asset['legacy']?['midi_voice_model592'];final digest=model is Map?model['digest']:null;
   if(digest is String)custom593=await _customReceipt593(digest);
   if(custom593!=null){final root=await _customRoot593();if(root==null||!current())return;bundle=_VocalBundle('${root.path}/$digest/bundle',digest as String);}
   else if(mobileOpenUtauAvailable){if(!await _prepareTeto585(context)||!current())return;}
   else {bundle=await _tetoBundle585(context);if(bundle==null||!current())return;}
   if(!mobileOpenUtauAvailable&&notes.isNotEmpty){if(bundle==null||!current())return;exe=await _ensureDawPython(context);if(exe==null||!current())return;}
  }else if(provider=='VOICEVOX'||provider=='AivisSpeech'){
   if(provider=='VOICEVOX'){if(!await voicevoxInstallPresent()&&(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment)))return;}
   else if(!await _ensureAivisScore(context))return;
   if(!current())return;voice=_clipVoice592(asset,provider)??await _readVocalVoice585(provider);
   // Reuse the installed speech catalogue and first-use voice/terms selection.
   voice??=await _chooseVocalVoice585(context,provider);if(voice==null||!current())return;
  }else{return;}
  if(notes.isEmpty){onNotice?.call('歌唱音源の準備完了。音符と歌詞を入力してください');return;}
  final channels=notes.map((n)=>(n['track'] as int,n['channel'] as int)).toSet();if(channels.length!=1||channels.single.$2==9)throw const FormatException('歌唱楽器は歌詞付き単旋律・1トラック/チャンネルに対応');
  final track=channels.single.$1,channel=channels.single.$2,singingScore=<String,dynamic>{...score,'notes':[for(final n in notes){...n,'lyric':(n['lyric'] as String).isEmpty?'あ':n['lyric'],if(provider=='OpenUtau'&&expressionFor600(asset,n)!=null)'expression600':expressionFor600(asset,n)}]},seconds=vocalScoreSeconds585(score);
  if(seconds>vocalLimitSeconds586)throw const FormatException('歌唱素材の長さは最大160秒');
  final rawParts=splitVocalScore586(singingScore,track,channel,minNoteTicks:provider=='OpenUtau'?openUtauMinNoteTicks775:speechMinNoteTicks775);
  final parts=provider=='OpenUtau'||(provider=='VOICEVOX'&&voice!.native592)?rawParts:speechBatches604(rawParts);
  final ouParts=provider=='OpenUtau'?openUtauParts587(parts):const <VocalSegment586>[];
  final node596=original.transfers.node(placement),priorityTick596=node596==null?0:(((original.transport.tick-(node596['start'] as int)+(node596['source_in'] as int))*960)/original.transport.rate).round().clamp(0,160*960).toInt();
  final source=File(asset['path'] as String),length=await source.length();if(length<1||length>16*1024*1024)throw const FormatException('MIDIファイル容量');final hash=(await sha256.bind(source.openRead()).first).toString();if(!current())return;
  await original.jobs.run(job,(reporter)async{
   final assets=Directory('${(await applicationDataRoot()).path}/assets');await assets.create(recursive:true);final dir=await assets.createTemp('vocal-instrument-');dest=dir;
   late Uint8List wav;late Json config;String label=provider;
   if(provider=='OpenUtau'&&mobileOpenUtauAvailable){final session=MobileOpenUtauSession();stop=session.cancel;wav=await session.run((root,registry,digest)async{config={...tetoClipConfig592(tetoConfig585(registry,preference:await _tetoPreference591(digest)),registry,asset,digest),'voicebankSha256':digest};return renderOpenUtauParts587(ouParts,'mobile312:$digest',config,(p)=>session.render(root,mobileOpenUtauPlan(p),config['singer'] as String,config['phonemizer'] as String),checkTarget,(a,b)=>reporter.report(15+a*60~/b),cache:openUtauCache587,onSegment599:previewSegment599,priorityTick596:priorityTick596,onPhrase598:previewPhrase598);},(_)=>reporter.report(15));label='重音テト（OpenUtau）';}
   else if(provider=='OpenUtau'){
    final b=bundle!,python=exe!;final upgrade=original.transport.running?null:await upgradeOpenUtau596(python,b.sha,(message)=>onNotice?.call(message));checkTarget();final runtime=upgrade==null?b:_VocalBundle(upgrade.path,upgrade.sha);await _stageWorkers(dir);for(final entry in ['openutau_admission.py','inference_budget.py']){final path=entry=='openutau_admission.py'?'assets/daw_runtime/$entry':'assets/environment/$entry';await File('${dir.path}/$entry').writeAsString(await rootBundle.loadString(path),flush:true);}
    final script='${dir.path}/openutau_admission.py',list='${dir.path}/list',cachePath='${(await applicationDataRoot()).path}/daw/openutau-cache589';
    await runOpenUtauAdmission(runtime.path,runtime.sha,render:false,run:()=>_run(python,['-I','-B',script,'openutau-list',runtime.path,list,'--runtime',runtime.path,'--sha256',runtime.sha,'--cache',cachePath],dir));checkTarget();
    final receipt=jsonDecode(await File('$list/receipt.json').readAsString()) as Json;config=custom593==null?tetoClipConfig592(tetoConfig585(receipt['registry'] as Json,preference:await _tetoPreference591(b.sha)),receipt['registry'] as Json,asset,b.sha):customConfig593(Map<String,dynamic>.from(asset['legacy']['midi_voice_model592'] as Map),custom593,receipt['registry'] as Json);reporter.report(15);
    final outputs589=<String,String>{},identity='desktop774:${runtime.sha}';
    wav=await renderOpenUtauParts587(ouParts,identity,config,(part)async{
     checkTarget();final path=outputs589[openUtauCache587.key(identity,config,part)];if(path==null)throw StateError('歌唱バッチ出力なし');final file=File(path);if(await file.length()>openUtauMaxWave759)throw const FormatException('歌唱WAV容量');return await file.readAsBytes();
    },checkTarget,(a,b)=>reporter.report(60+a*15~/b),cache:openUtauCache587,priorityTick596:priorityTick596,onPhrase598:previewPhrase598,onSegment599:previewSegment599,prepare589:(missing)async{
     final request=File('${dir.path}/batch589.json'),out='${dir.path}/batch589';
     await request.writeAsString(jsonEncode([for(final part in missing){'score':openUtauMidi587(part),'track':0,'channel':0,'config':config}]),flush:true);checkTarget();
     final cancelFile=File('${dir.path}/cancel589');
     void requestStop589(){try{cancelFile.writeAsStringSync('stop',flush:true);}catch(_){/* target check still rejects stale output */}}
     stop=requestStop589;final ready602=<int>{},read599=<int>{};Future<void>? reading602;
     final offsets602=<String,List<int>>{};
     for(final part in ouParts){(offsets602[openUtauCache587.key(identity,config,part.score)]??=[]).add(part.offset);}
     final missingKeys602=[for(final part in missing)openUtauCache587.key(identity,config,part)];
     Future<void> scan602()async{
      try{
       if(cancelled||!current()){requestStop589();return;}
       for(var i=0;i<missing.length;i++){
        if(cancelled||!current()){requestStop589();return;}
        if(!ready602.contains(i)&&await File('$out/phrase-$i/receipt.json').exists())ready602.add(i);
        if(!ready602.contains(i)||read599.contains(i))continue;
        final receipt=await readVocalReceipt603('$out/phrase-$i',runtime.sha,missing[i]);
        if(receipt!=null){
         // Even if the score was edited while the receipt was read, this exact
         // model/phrase hash is reusable. Only current targets get live audio.
         openUtauCache587.put(missingKeys602[i],receipt.raw);
         final audio=receipt.audio;read599.add(i);publishPreview598(audio);for(final offset in offsets602[missingKeys602[i]]??const <int>[])publishSegment599(offset,audio);
        }
       }
       reporter.report(15+ready602.length*45~/missing.length);
      }catch(_){/* A transient receipt read never invalidates the full render. */}
     }
     final monitor=Timer.periodic(const Duration(milliseconds:150),(_){if(reading602==null)reading602=scan602().whenComplete(()=>reading602=null);});
     try{await runOpenUtauAdmission(runtime.path,runtime.sha,render:true,run:()=>_run(python,['-I','-B',script,'openutau-batch',request.path,out,'--runtime',runtime.path,'--sha256',runtime.sha,'--cache',cachePath,'--cancel-file',cancelFile.path],dir,timeout:const Duration(minutes:30)));}catch(_){checkTarget();rethrow;}finally{monitor.cancel();await reading602;stop=null;}
     checkTarget();
     for(var i=0;i<missing.length;i++)outputs589[openUtauCache587.key(identity,config,missing[i])]='$out/phrase-$i/singing.wav';
    });label=custom593==null?'重音テト（OpenUtau）':'OpenUtau: ${config['singer']}';
   }else if(provider=='VOICEVOX'||provider=='AivisSpeech'){
    final v=voice!,identity=provider=='VOICEVOX'&&v.native592?null:await _speechIdentity605(provider);checkTarget();
    void onNote(VoiceScore part,VoiceScoreNote n,Uint8List raw){final at=parts.firstWhere((p)=>identical(p.score,part)).offset+n.start,score=singleSpeechNote605(n);previewPhrase598(score,raw);previewSegment599((offset:at,score:score),raw);}
    if(provider=='VOICEVOX'){
     final client=InstalledVoicevox();stop=client.cancel;
     try{wav=await renderVocalSegments586(parts,(p,progress)=>v.native592?client.renderScore(p,v.id,progress,native592:v.native592):renderSpeechCached605(p,identity,v.id,(sub,report,emit)=>client.renderScore(sub,v.id,report,onNote604:emit),checkTarget,progress,(n,raw)=>onNote(p,n,raw)),checkTarget,(a,b)=>reporter.report(a*75~/b),onPhrase598:previewPhrase598,onSegment599:v.native592?previewSegment599:null);}finally{client.cancel();}
     label='VOICEVOX: ${v.name}';config={'styleId':v.id,'credit':v.name,'native592':v.native592,'terms':'https://voicevox.hiroshiba.jp/term/'};
    }else{
     final client=AivisScoreClient();stop=client.cancel;
     try{wav=await renderVocalSegments586(parts,(p,progress)=>renderSpeechCached605(p,identity,v.id,(sub,report,emit)=>client.render(sub,v.id,report,onNote604:emit),checkTarget,progress,(n,raw)=>onNote(p,n,raw)),checkTarget,(a,b)=>reporter.report(a*75~/b),onPhrase598:previewPhrase598);}finally{await client.close();}
     label='AivisSpeech: ${v.name}';config={'styleId':v.id,'credit':v.name,'terms':'https://aivis-project.com/terms/'};
    }
   }
   checkTarget();final file=File('${dir.path}/render.wav'),opus='${dir.path}/render.opus';final envelope=await finishVocalAudio594(wav,seconds,file.path);checkTarget();reporter.report(82);await runAudioJob({'op':'convert_opus','source':file.path,'path':opus,'warm_preview602':true});checkTarget();reporter.report(90);
   await File('${dir.path}/vocal-receipt.json').writeAsString(jsonEncode({'provider':provider,'config':config,'source_sha256':hash,'label':label,'wave587':envelope}),flush:true);
   // Windows Directory.list may return a different separator spelling than
   // the interpolated path. Compare directory-entry names, not path strings.
   await cleanupVocalOutput603(dir);
   if(!await File(opus).exists()||await File(opus).length()==0||!await File('${dir.path}/vocal-receipt.json').exists())throw StateError('歌唱生成ファイルの保存に失敗しました');
   final elapsed605=clock605.elapsedMilliseconds;await _diagnose('vocal-generation605','provider=$provider; first_audio_ms=${firstAudio605??-1}; generation_ms=$elapsed605; score_seconds=$seconds; RTF=${(elapsed605/1000/seconds).toStringAsFixed(3)}; excludes wait for stopped transport');
   await waitForCommit();final latest=DockServices.of(context);latest.execute({'op':'set_midi_plugin_render','id':placement,'path':opus,'source_sha256':hash,'label':label,'expected_revision':latest.snapshot['revision']});committed=true;
  },onCancel:(){cancelled=true;stop?.call();});
  onNotice?.call('歌唱音源を譜面に反映しました');
 }on ProductionCancelled{/* Superseded edits and explicit cancellation are not errors. */}catch(e){if(!cancelled&&current()){await _diagnose('vocal-instrument585',e);final first=e.toString().split('\n').first;onNotice?.call('歌唱音源: ${first.length>200?first.substring(0,200):first}（詳細: daw/diagnostics/vocal-instrument585-last.txt）');}}finally{final dir=dest;if(!committed&&dir!=null){try{if(await dir.exists())await dir.delete(recursive:true);}catch(e){await _diagnose('vocal-cleanup586',e);}}}
}
