import 'dart:io';
import 'package:avs_next/export_delivery946.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  late Directory temp;
  setUp(()async{temp=await Directory.systemTemp.createTemp('avs-export946-');});
  tearDown(()async{await temp.delete(recursive:true);});
  test('AVI and optional subtitles designate actual published bytes',()async{
    final movie=await File('${temp.path}/movie.avi').writeAsBytes([1,2]);
    final vtt=await File('${temp.path}/captions.vtt').writeAsString('WEBVTT');
    expect(await publishedExportFiles946(temp.path,movie:true,mp4:false,sidecar:vtt),[movie.path,vtt.path]);
    expect(await publishedExportFiles946(temp.path,movie:false,mp4:false,sidecar:vtt),isEmpty);
  });
  test('published digest picks final bundle rather than the encoder work path',()async{
    final bundle=await Directory('${temp.path}/Bundle').create();
    final media=await File('${bundle.path}/digest.mp4').writeAsBytes([1,2]);
    final subtitles=await File('${bundle.path}/digest.srt').writeAsBytes([3]);
    final chapters=await File('${bundle.path}/chapters.txt').writeAsBytes([4]);
    expect(await publishedExportFiles946('not-published',movie:true,mp4:true,digestRoot:temp),[media.path,subtitles.path,chapters.path]);
  });
  test('exclusive copy keeps source bytes and refuses replacement',()async{
    final src=await File('${temp.path}/source.mp4').writeAsBytes([1,2,3]);
    final dst=File('${temp.path}/destination.mp4');
    expect(await copyExportExclusive946(src,dst),isTrue);
    await expectLater(copyExportExclusive946(src,dst),throwsA(isA<FileSystemException>()));
    expect(await dst.readAsBytes(),[1,2,3]);
    expect(await src.readAsBytes(),[1,2,3]);
  });
}
