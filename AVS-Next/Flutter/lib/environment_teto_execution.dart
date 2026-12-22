import 'mobile_teto_speech314.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'environment_python.dart';
import 'inference_memory.dart';
import 'environment_teto_speech.dart';
import 'environment_voice_execution.dart';
import 'platform/native_library.dart' as platform;

// One owned legacy speech-like renderer per utterance. Closing stdin lets the
// Python supervisor kill its render process group before temporary files go away.
class InstalledTeto {
  final _mobile=MobileTetoSpeechClient();
  Process? _process;Future<void>? _closing;bool _cancelled=false,_busy=false;
  void _check(){if(_cancelled)throw StateError('音声制作を中断しました');}
  Future<void> _stopInput(Process p)=>_closing??=p.stdin.close().then<void>((_) {},onError:(Object _,StackTrace __){});
  void cancel(){_cancelled=true;_mobile.cancel();final p=_process;if(p!=null)unawaited(_stopInput(p));}
  Future<Uint8List> execute(String mode,{int? style,String? text,double speed=1,double volume=1})async{
    _check();if(_busy)throw StateError('重音テト処理中');_busy=true;
    Directory? temp;ExclusiveInferenceLease? memory;
    try{
      if(mode!='voices'&&(mode!='synthesize'||style!=0))throw ArgumentError('重音テトスタイル不正');
      if(platform.environmentLlamaRid==null){
        if(!mobileTetoSpeechAvailable)throw UnsupportedError('モバイルWORLDLINE未接続');
        return mode=='voices'?await _mobile.voices():await _mobile.synthesize(text??'',speed,volume);
      }
      if(mode=='synthesize')memory=inferenceMemory.claimExclusive('重音テト 話し声風合成');
      final voice=await voicevoxRuntimeRoot(),ou=await tetoRuntimeRoot();
      final path=jsonDecode(await File('${voice.path}/python-path.json').readAsString());
      if(path is! String||path.isEmpty||File(path).absolute.path!=path||!await File(path).exists())throw StateError('設定でVOICEVOXを再検査してください');
      await verifyDesktopPython(path);_check();
      final dir=await Directory.systemTemp.createTemp('avs-teto-job-');temp=dir;await stageTetoWorker(dir);
      final job=Directory('${dir.path}/job');await job.create();
      if(mode=='synthesize')await File('${job.path}/request.json').writeAsString(jsonEncode({'text':text?.replaceAll(RegExp(r'[\r\n\t]+'),' '),'speed':speed,'volume':volume}),flush:true);
      _check();final p=await Process.start(path,['-I','-S','-B','-u','${dir.path}/teto_probe.py',voice.path,ou.path,platform.environmentLlamaRid!,job.path,mode],workingDirectory:dir.path,runInShell:false);_process=p;_closing=null;if(_cancelled)cancel();
      final tail=<int>[];final drains=Future.wait([p.stdout.drain<void>(),p.stderr.forEach((b){tail.addAll(b);if(tail.length>8192)tail.removeRange(0,tail.length-8192);})]);
      try{
        final code=await p.exitCode.timeout(const Duration(minutes:32));await drains.timeout(const Duration(seconds:10));_check();
        if(code!=0)throw StateError('重音テト検査・合成失敗 $code: ${utf8.decode(tail,allowMalformed:true)}');
        final result=File('${job.path}/${mode=='voices'?'voices.json':'speech.wav'}');final size=await result.length();
        if(size<=0||size>(mode=='voices'?65536:128*1024*1024))throw const FormatException('重音テト出力容量上限');
        return await result.readAsBytes();
      }finally{
        await _stopInput(p);try{await p.exitCode.timeout(const Duration(seconds:30));}on TimeoutException{p.kill();await p.exitCode.timeout(const Duration(seconds:5));}_process=null;
      }
    }finally{_busy=false;try{if(temp!=null)await temp.delete(recursive:true);}finally{memory?.release();}}
  }
}
