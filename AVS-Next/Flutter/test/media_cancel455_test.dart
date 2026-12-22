import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/media_cancel455.dart';

void main(){
  test('cancellable copy preserves exact bytes and reports actual count',()async{
    final dir=await Directory.systemTemp.createTemp('avs455-');
    try{
      final token=MediaCancel455('${dir.path}/cancel'),dest=File('${dir.path}/output');
      var count=0;
      await copyMedia455(Stream.fromIterable([[1,2],[3,4,5]]),dest,token,onProgress:(n)=>count=n);
      expect(await dest.readAsBytes(),[1,2,3,4,5]);expect(count,5);
      token.request();await expectLater(copyMedia455(Stream.value([9]),dest,token),throwsA(isA<MediaCancelled455>()));
      expect(await dest.readAsBytes(),[1,2,3,4,5]);
    }finally{await dir.delete(recursive:true);}
  });
  test('copy stops before writing the next chunk and closes the file',()async{
    final dir=await Directory.systemTemp.createTemp('avs455-');
    try{
      final token=MediaCancel455('${dir.path}/cancel'),dest=File('${dir.path}/output');
      Stream<List<int>> source()async*{yield [1,2];token.request();yield [3,4];}
      await expectLater(copyMedia455(source(),dest,token),throwsA(isA<MediaCancelled455>()));
      expect(await dest.readAsBytes(),[1,2]);await dest.delete();
    }finally{await dir.delete(recursive:true);}
  });
  test('marker crosses an isolate and terminates a real child process',()async{
    final dir=await Directory.systemTemp.createTemp('avs455-');
    try{
      final token=MediaCancel455('${dir.path}/cancel'),started='${dir.path}/started';
      final child=Isolate.run(()async{
        final p=await Process.start('sleep',['30']);
        final watch=watchMediaProcess455(p,token);
        try{await File(started).writeAsString('ready');final r=await waitMediaProcess455(p,p.stdout.drain<void>(),p.stderr.drain<void>());return r.first as int;}
        finally{watch?.cancel();p.kill();}
      });
      try{final clock=Stopwatch()..start();while(!File(started).existsSync()&&clock.elapsedMilliseconds<5000){await Future<void>.delayed(const Duration(milliseconds:20));}expect(File(started).existsSync(),isTrue);}
      finally{token.request();expect(await child.timeout(const Duration(seconds:5)),isNot(0));}
    }finally{await dir.delete(recursive:true);}
  },skip:Platform.isWindows?'POSIX sleep fixture':false);
}
