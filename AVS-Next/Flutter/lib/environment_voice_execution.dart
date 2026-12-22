import 'speech_install_readiness949.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'environment_python.dart';
import 'inference_memory.dart';
import 'bundled_voice.dart';
import 'voice_score295.dart';
import 'platform/native_library.dart' as platform;

Future<Directory> voicevoxRuntimeRoot()async{
  final rid=platform.environmentLlamaRid;
  if(rid==null)throw UnsupportedError('このOSの内蔵VOICEVOXは未接続');
  return Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/voicevox/$rid');
}
Future<bool> voicevoxInstallPresent()async{
  if(bundledVoiceAvailable)return bundledVoicePresent();
  try{return await desktopVoicevoxFiles949(await voicevoxRuntimeRoot());}catch(_){return false;}
}
Future<void> _voiceDiagnostic605(String detail)async{try{final root=await platform.applicationDataRoot(),file=File('${root.path}/daw/diagnostics/voicevox-backend605-last.txt');await file.parent.create(recursive:true);await file.writeAsString('${DateTime.now().toIso8601String()}\n$detail',flush:true);}catch(_){}}
// One owned process per request. No HTTP, no external engine, and no permanent model process.
class InstalledVoicevox {
  Process? _process;bool _cancelled=false,_gpuDisabled605=false;String? _gpuFallback605;final _bundled=BundledVoiceCancel();
  void check(){if(_cancelled)throw StateError('音声制作を中断しました');}
  void cancel(){_cancelled=true;_bundled.stop();_process?.kill();}
  Future<Uint8List> execute(String mode,{int? style,String? text,double speed=1,double volume=1})async{
    check();if(bundledVoiceAvailable)return executeBundledVoice(mode,style:style,text:text,speed:speed,volume:volume,cancel:_bundled);final root=await voicevoxRuntimeRoot();
    if(mode=='synthesize'){
      final model=File('${root.path}/0.16.4/voicevox/0.vvm');
      if(await FileSystemEntity.type(model.path,followLinks:false)!=FileSystemEntityType.file)throw StateError('VOICEVOXモデルを設定で再検査してください');
      final bytes=await model.length();check();
      return inferenceMemory.runModel(InferenceWork.speech,bytes,()=>_desktop(root,mode,style:style,text:text,speed:speed,volume:volume),check:check);
    }
    return _desktop(root,mode,style:style,text:text,speed:speed,volume:volume);
  }
  Future<Uint8List> singingVoices592()async{
    check();if(bundledVoiceAvailable)return Uint8List.fromList(utf8.encode('[]'));return _desktop(await voicevoxRuntimeRoot(),'singing_voices',speed:1,volume:1);
  }
  Future<Uint8List> renderScore(VoiceScore score,int style,void Function(int,int) progress,{bool native592=false,void Function(VoiceScoreNote,Uint8List)? onNote604})async{
    check();score.validate();if(style<0||style>2147483647)throw const FormatException('スタイルID不正');
    if(native592&&bundledVoiceAvailable)throw UnsupportedError('この環境では歌唱専用CORE未接続');
    if(bundledVoiceAvailable){final wav=await renderBundledVoiceScore(score,style,_bundled,progress,onNote604:onNote604);check();verifyVoiceScoreWave(score,wav);return wav;}
    final root=await voicevoxRuntimeRoot();final model=File('${root.path}/0.16.4/voicevox/0.vvm');
    if(await FileSystemEntity.type(model.path,followLinks:false)!=FileSystemEntityType.file)throw StateError('VOICEVOXモデルを設定で再検査してください');
    final request={'schema':2,'lines':[for(final n in score.notes){'styleId':style,'text':n.lyric}],'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0,'notes':[for(final n in score.notes){'start':n.start,'length':n.length,'midi':n.midi,'intensity':n.intensity}],'scoreTicks':score.ticks};
    final bytes=await model.length();check();final wav=await inferenceMemory.runModel(InferenceWork.speech,bytes,()async{
      final mode=native592?'singing_score':'synthesize';var emitted=false;
      void emit(VoiceScoreNote n,Uint8List data){emitted=true;onNote604?.call(n,data);}
      if(!_gpuDisabled605&&await File('${root.path}/gpu605/.avs-receipt.json').exists()){
        try{return await _desktop(root,mode,speed:1,volume:1,scoreRequest:request,progress:progress,score604:score,onNote604:native592?null:emit,gpu605:true);}
        catch(e){check();_gpuDisabled605=true;if(emitted)rethrow;_gpuFallback605='GPU failed before publication; CPU fallback: $e';await _voiceDiagnostic605(_gpuFallback605!);}
      }
      return _desktop(root,mode,speed:1,volume:1,scoreRequest:request,progress:progress,score604:score,onNote604:native592?null:onNote604);
    },check:check);check();
    // Legacy worker emits a canonical 44-byte PCM header; validate length as well.
    verifyVoiceScoreWave(score,wav);return wav;
  }
  Future<Uint8List> _desktop(Directory root,String mode,{int? style,String? text,required double speed,required double volume,Map<String,dynamic>? scoreRequest,void Function(int,int)? progress,VoiceScore? score604,void Function(VoiceScoreNote,Uint8List)? onNote604,bool gpu605=false})async{
    final record=File('${root.path}/python-path.json');
    if(!await record.exists())throw UnsupportedError('設定でVOICEVOX COREを導入・検査してください');
    final path=jsonDecode(await record.readAsString());
    if(path is! String||path.isEmpty||File(path).absolute.path!=path||!await File(path).exists())throw StateError('VOICEVOX用Pythonを設定で再検査してください');
    await verifyDesktopPython(path);check();
    final job=await Directory.systemTemp.createTemp('avs-voice-job-');
    try{
      for(final name in ['llama_install.py','runtime_install.py','voice_worker.py','voice_run.py','inference_budget.py','voice_pack433.py']){
        await File('${job.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);
      }
      if(mode=='synthesize'||mode=='singing_score')await File('${job.path}/request.json').writeAsString(jsonEncode(scoreRequest??{'schema':1,'lines':[{'styleId':style,'text':text?.replaceAll(RegExp(r'[\r\n\t]+'),' ')}],'speed':speed,'pitch':0,'intonation':1,'volume':volume,'gapMs':0}),flush:true);
      check();final proc=await Process.start(path,['-I','-X','utf8','-S','-B','-u','${job.path}/voice_run.py',root.path,job.path,mode,if(gpu605)'--gpu605'],workingDirectory:job.path,runInShell:false);_process=proc;
      if(_cancelled)proc.kill();
      final tail=<int>[];
      final drains=Future.wait([proc.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).asyncMap((line)async{final m=RegExp(r'^(\d+)/(\d+)$').firstMatch(line);if(m==null)return;final a=int.parse(m[1]!),b=int.parse(m[2]!);if(b<1||a<1||a>b||b>128)return;
       if(onNote604!=null&&score604!=null&&b==score604.notes.length&&!_cancelled){try{final note=score604.notes[a-1],f=File('${job.path}/note-${(a-1).toString().padLeft(4,'0')}.pcm');if(await f.length()==note.length*50){final wav=voiceScoreWave(await f.readAsBytes());verifyVoiceScoreWave(VoiceScore([VoiceScoreNote(0,note.length,note.midi,note.intensity,note.lyric)],note.length),wav);if(!_cancelled)onNote604(note,wav);}}catch(_){/* final score remains authoritative */}}
       progress?.call(a,b);}).drain<void>(),proc.stderr.forEach((b){tail.addAll(b);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
      try{final code=await proc.exitCode.timeout(Duration(minutes:scoreRequest==null?5:30));await drains.timeout(const Duration(seconds:10));check();if(code!=0)throw StateError('VOICEVOX合成・検査失敗 $code: ${utf8.decode(tail,allowMalformed:true)}');
        if(scoreRequest!=null)await _voiceDiagnostic605('VOICEVOX score backend=${gpu605?'GPU sidecar':'default'}\n${_gpuFallback605??''}\n${utf8.decode(tail,allowMalformed:true)}');final catalogue=mode=='voices'||mode=='singing_voices';final result=File('${job.path}/${catalogue?'voices.json':'dialogue.wav'}');final size=await result.length();if(size<=0||size>(catalogue?1024*1024:16*1024*1024))throw const FormatException('音声ワーカー出力上限');return await result.readAsBytes();
      }finally{proc.kill();try{await proc.exitCode.timeout(const Duration(seconds:5));}catch(_){} _process=null;}
    }finally{await job.delete(recursive:true);}
  }
}
