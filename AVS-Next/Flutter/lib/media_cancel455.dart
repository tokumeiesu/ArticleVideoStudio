import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'platform/native_library.dart' as platform;

/// File-backed cancellation shared by the GUI and import isolates. The marker
/// lives in the unpublished import directory; that directory stays alive until
/// the worker and all child processes have completed their cleanup.
class MediaCancelled455 implements Exception {
  const MediaCancelled455();
  @override String toString()=> '素材取り込みを取り消しました';
}
class MediaCancel455 {
  const MediaCancel455(this.path);
  final String path;
  bool get requested=>File(path).existsSync();
  void check(){if(requested)throw const MediaCancelled455();}
  void request(){File(path).writeAsStringSync('cancel',flush:true);}
}

/// Stop a child without killing the owning isolate, which must close handles
/// and remove its incomplete output. On Windows Process.kill uses termination.
Timer? watchMediaProcess455(Process process,MediaCancel455? cancel){
  if(cancel==null)return null;
  bool poll(){if(!cancel.requested)return false;terminateMediaProcess455(process);return true;}
  if(poll())return null;return Timer.periodic(const Duration(milliseconds:100),(timer){if(poll())timer.cancel();});
}

void terminateMediaProcess455(Process process){
  platform.terminateMediaChild532(process);
}

/// Wait for both pipes, even when a parser fails, before closing output files.
Future<List<dynamic>> waitMediaProcess455(Process p,Future<dynamic> out,Future<dynamic> err)async{
  final tasks=<Future<dynamic>>[p.exitCode,out,err];
  try{return await Future.wait<dynamic>(tasks,eagerError:true);}
  catch(_){terminateMediaProcess455(p);try{await Future.wait<dynamic>(tasks);}catch(_){/* preserve the initial error */}rethrow;}
}

Future<ProcessResult> mediaProbe455(String executable,List<String> args,MediaCancel455? cancel)async{
  cancel?.check();
  if(cancel==null)return Process.run(executable,args,runInShell:false);
  final p=await Process.start(executable,args,runInShell:false);
  final watch=watchMediaProcess455(p,cancel);
  try{
    final out=p.stdout.transform(utf8.decoder).join(),err=p.stderr.transform(utf8.decoder).join();
    final result=await waitMediaProcess455(p,out,err);
    cancel.check();return ProcessResult(p.pid,result[0] as int,result[1],result[2]);
  }finally{watch?.cancel();p.kill();}
}

/// Bounded streaming copy. Do not leave a buffered asynchronous write running
/// when the caller removes the unpublished directory.
Future<void> copyMedia455(Stream<List<int>> source,File dest,MediaCancel455 cancel,{void Function(int bytes)? onProgress})async{
  cancel.check();final sink=await dest.open(mode:FileMode.write);
  try{var bytes=0;final clock=Stopwatch()..start();await for(final chunk in source){cancel.check();await sink.writeFrom(chunk);bytes+=chunk.length;cancel.check();if(clock.elapsedMilliseconds>=250){onProgress?.call(bytes);clock.reset();}}cancel.check();await sink.flush();cancel.check();onProgress?.call(bytes);}
  finally{await sink.close();}
}
