import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'environment_aivis.dart';
import 'voice_score295.dart';
import 'inference_memory.dart';
import 'environment_python.dart';
import 'platform/native_library.dart' as platform;

// One AVS-owned Aivis engine per catalogue or conversation job. The IPC has
// no endpoint parameter. Closing stdin cancels and tears down the engine.
class InstalledAivis {
  Process? _process;
  StreamIterator<String>? _replies;
  Future<void>? _stderrDone;
  Future<void>? _inputClosed;
  Directory? _job;
  RandomAccessFile? _lease;
  ExclusiveInferenceLease? _memory;
  bool _claimed=false,_locked=false,_cancelled=false,_executing=false;
  final _tail=<int>[];
  void _check(){if(_cancelled)throw StateError('音声制作を中断しました');}
  void cancel(){_cancelled=true;final p=_process;if(p!=null){_inputClosed??=p.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});}}
  Future<void> _start()async{
    _check();claimAivis();_claimed=true;_memory=inferenceMemory.claimExclusive('AivisSpeech 会話制作');
    final root=await aivisRuntimeRoot();final record=File('${root.path}/python-path.json');
    if(!await record.exists())throw StateError('設定でAivisSpeechを導入・再検査してください');
    final path=jsonDecode(await record.readAsString());
    if(path is! String||path.isEmpty||File(path).absolute.path!=path||!await File(path).exists())throw StateError('AivisSpeech用Pythonを設定で再検査してください');
    _check();final lease=await File('${root.path}/install.lock').open(mode:FileMode.append);_lease=lease;
    await lease.lock(FileLock.exclusive);_locked=true;
    await verifyDesktopPython(path);_check();
    final job=await Directory.systemTemp.createTemp('avs-aivis-job-');_job=job;
    for(final name in ['llama_install.py','runtime_install.py','aivis_install.py','aivis_run.py','inference_budget.py']){
      await File('${job.path}/$name').writeAsString(await rootBundle.loadString('assets/environment/$name'),flush:true);
    }
    await File('${job.path}/aivis_score296.py').writeAsString(await rootBundle.loadString('assets/embedded_python/aivis_score296.py'),flush:true);
    await File('${job.path}/aivmx_metadata278.py').writeAsString(await rootBundle.loadString('assets/embedded_python/aivmx_metadata278.py'),flush:true);
    _check();final proc=await Process.start(path,['-I','-S','-B','-u','${job.path}/aivis_run.py',root.path,platform.environmentLlamaRid!,job.path],workingDirectory:job.path,runInShell:false);_process=proc;
    _replies=StreamIterator(proc.stdout.transform(const Utf8Decoder()).transform(const LineSplitter()));
    _stderrDone=proc.stderr.forEach((b){_tail.addAll(b);if(_tail.length>8192)_tail.removeRange(0,_tail.length-8192);});
    if(_cancelled){cancel();_check();}
  }
  Future<Uint8List> execute(String mode,{int? style,String? text,double speed=1,double volume=1,VoiceScoreNote? note,String? hubUuid,VoiceScore? score604,XFile? localAivis823,void Function(String)? report823,void Function(VoiceScoreNote,Uint8List)? onNote604})async{
    _check();if(_executing)throw StateError('AivisSpeechの別要求が処理中です');_executing=true;
    try{
      if(!['voices','synthesize','score_note','hub_install','score_batch604','local_install823'].contains(mode)||(mode=='local_install823')!=(localAivis823!=null)||(mode=='score_batch604')!=(score604!=null)||(mode=='score_note')!=(note!=null)||(mode=='hub_install')!=(hubUuid!=null))throw ArgumentError('Unknown speech request');
      if(_process==null)await _start();_check();
      final proc=_process!,job=_job!,name=const ['voices','hub_install','local_install823'].contains(mode)?'voices.json':'dialogue.wav';final file=File('${job.path}/$name');
      if(await file.exists())await file.delete();
      String? importedDigest;
      if(localAivis823!=null){
        final size=await localAivis823.length();if(size<32)throw const FormatException('AIVMXファイル形式不正');
        final staged=File('${job.path}/import823.aivmx'),out=await staged.open(mode:FileMode.write);
        var sent=0,progress=-1;
        try{
          await for(final block in localAivis823.openRead()){
            _check();sent+=block.length;if(sent>size)throw StateError('AIVMXファイルが変更されました');
            await out.writeFrom(block);final p=sent*100~/size;if(p!=progress){progress=p;report823?.call('AIVMX検証用コピー '+p.toString()+'%');}
          }
          await out.flush();
        }finally{await out.close();}
        if(sent!=size)throw StateError('AIVMXファイルの読み込みが不完全です');
        importedDigest=(await sha256.bind(staged.openRead()).first).toString();_check();
        report823?.call('AIVMXをAVS内蔵エンジンで試験合成中');
      }
      score604?.validate();final request=jsonEncode(score604!=null?{'mode':mode,'style':style,'ticks':score604.ticks,'notes':[for(final n in score604.notes){'start':n.start,'length':n.length,'midi':n.midi,'intensity':n.intensity,'text':n.lyric}]}:{'mode':mode,if(mode=='hub_install')'uuid':hubUuid,if(importedDigest!=null)'sha256':importedDigest,if(!const ['voices','hub_install','local_install823'].contains(mode))...{'style':style,'text':text,'speed':speed,'volume':volume},if(note!=null)...{'midi':note.midi,'intensity':note.intensity,'frames':note.length*25}});
      if(utf8.encode(request).length>65535)throw const FormatException('AivisSpeech要求容量上限');
      _check();proc.stdin.writeln(request);await proc.stdin.flush();
      var next604=0;
      while(true){
       if(!await _replies!.moveNext().timeout(Duration(minutes:const ['hub_install','local_install823'].contains(mode)?40:14)))throw StateError('AivisSpeech応答失敗: ${utf8.decode(_tail,allowMalformed:true)}');
       _check();final line=_replies!.current;if(line=='OK $name')break;
       if(score604==null||line!='NOTE604 $next604'||next604>=score604.notes.length)throw StateError('AivisSpeech歌唱応答不正: $line');
       final n=score604.notes[next604],piece=File('${job.path}/note604-$next604.pcm');
       if(await piece.length()!=n.length*50)throw const FormatException('Aivis歌唱PCM長不一致');
       final wav=voiceScoreWave(await piece.readAsBytes());verifyVoiceScoreWave(VoiceScore([VoiceScoreNote(0,n.length,n.midi,n.intensity,n.lyric)],n.length),wav);_check();onNote604?.call(n,wav);await piece.delete();next604++;
      }
      if(score604!=null&&next604!=score604.notes.length)throw StateError('AivisSpeech歌唱音符が不足');
      _check();final size=await file.length();if(size<=0||size>(name=='voices.json'?4*1024*1024:64*1024*1024))throw const FormatException('AivisSpeech出力容量上限');
      return await file.readAsBytes();
    }catch(_){await close();rethrow;}finally{_executing=false;}
  }
  Future<void> close()async{
    cancel();final proc=_process;
    try{
      if(proc!=null){try{await _inputClosed?.timeout(const Duration(seconds:5));}catch(_){}
        try{await proc.exitCode.timeout(const Duration(seconds:25));}on TimeoutException{proc.kill();await proc.exitCode.timeout(const Duration(seconds:5));}
        await _replies?.cancel();try{await _stderrDone?.timeout(const Duration(seconds:5));}catch(_){}
      }
    }finally{
      _process=null;_replies=null;
      try{final job=_job;if(job!=null&&await job.exists())await job.delete(recursive:true);}finally{
        try{if(_locked)await _lease!.unlock();}finally{try{await _lease?.close();}finally{_lease=null;_locked=false;if(_claimed){releaseAivis();_claimed=false;}_memory?.release();_memory=null;}}
      }
    }
  }
}
