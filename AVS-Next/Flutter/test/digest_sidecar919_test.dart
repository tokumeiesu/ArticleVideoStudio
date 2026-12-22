import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import '../lib/digest_sidecar919.dart';

void main(){
 final plan=<String,dynamic>{'id':'a','start':31500,'duration':9659,'end':41159,
   'intro':'n','members':['a','b','c'],'captions':['c1','c2','c3'],'headings':[]};
 final receipt=<String,dynamic>{'plan':plan,'cues':[
   {'start':37559,'end':38709,'text':'日本語の字幕\r\n\r\n原文を保持。'},
   {'start':38709,'end':39909,'text':'再編集した字幕'},
 ],'chapters':[
   {'tick':31500,'title':'冒頭ナレーション'},
   {'tick':37559,'title':'先頭の章'},
   {'tick':38709,'title':'第2章'},
   {'tick':39909,'title':'第3章'},
 ]};
 final approved=parseDigestSidecars919(receipt,plan);
 test('zero-based UTF-8 SRT and plain chapter times include narration without rounding the video',(){
   final files=encodeDigestSidecars919(approved,1000,subtitles:true,chapters:true,mediaStem:'movie');
   expect(files['movie.srt'],'1\n00:00:06,059 --> 00:00:07,209\n日本語の字幕\n原文を保持。\n\n2\n00:00:07,209 --> 00:00:08,409\n再編集した字幕\n');
   expect(files['chapters.txt'],'00:00:00.000\t冒頭ナレーション\n00:00:06.059\t先頭の章\n00:00:07.209\t第2章\n00:00:08.409\t第3章\n');
   expect(utf8.decode(utf8.encode(files['movie.srt']!)),files['movie.srt']);
   expect(encodeDigestSidecars919(approved,1000,subtitles:false,chapters:true,mediaStem:'digest').keys,
       ['chapters.txt']);
   expect(formatDigestOffset919(144000,0,48000),'00:00:03.000');
 });
 test('rejects stale plan, unrelated timing, and malformed chapter text',(){
   expect(()=>parseDigestSidecars919({...receipt,'plan':{...plan,'id':'different'}},plan),throwsFormatException);
   expect(()=>parseDigestSidecars919({...receipt,'cues':[{'start':31500,'end':41160,'text':'範囲外'}]},plan),throwsFormatException);
   expect(()=>parseDigestSidecars919({...receipt,'chapters':[{'tick':31500,'title':'未知\t章'},...(receipt['chapters'] as List).skip(1)]},plan),throwsFormatException);
 });
 test('publishes rendered media and chosen sidecars together; neither file nor bundle overwrites',()async{
   final root=await Directory.systemTemp.createTemp('avs-sidecars919-');
   addTearDown(()=>root.delete(recursive:true));
   final job=await Directory('${root.path}/job').create();
   Future<Map<String,dynamic>> fakeRender(String path) async{
     final dir=await Directory(path).create();
     await File('${dir.path}/movie.avi').writeAsBytes(List.filled(128,123));
     return {'message':'old temporary path'};
   }
   await publishDigestSidecarBundle919(root,job,'avi',approved,1000,
      subtitles:true,chapters:true,check:(){},render:fakeRender);
   final bundle=Directory('${root.path}/Bundle'),captions=File('${bundle.path}/movie.srt');
   final before=await captions.readAsBytes();
   expect(await File('${bundle.path}/movie.avi').exists(),true);
   expect(await File('${bundle.path}/chapters.txt').exists(),true);
   expect(utf8.decode(before).startsWith('1\n00:00:06,059 '),true);
   expect(await job.list().toList(),isEmpty);
   await expectLater(publishDigestSidecarBundle919(root,job,'avi',approved,1000,
     subtitles:true,chapters:false,check:(){},render:fakeRender),throwsStateError);
   expect(await captions.readAsBytes(),before);
 });
 test('late media or sidecar failure leaves no published output',()async{
   final root=await Directory.systemTemp.createTemp('avs-sidecar-failed919-');
   addTearDown(()=>root.delete(recursive:true));
   final job=await Directory('${root.path}/job').create();
   for(final fail in ['render','sidecar']){
     await expectLater(publishDigestSidecarBundle919(root,job,'avi',approved,1000,
       subtitles:true,chapters:true,check:(){},render:(path)async{
         final dir=await Directory(path).create();
         await File('${dir.path}/movie.avi').writeAsBytes(List.filled(128,90));
         if(fail=='render')throw StateError('synthetic late render failure');
         await File('${dir.path}/chapters.txt').writeAsString('must not overwrite');
         return {};
       }),throwsA(anything));
     expect(await Directory('${root.path}/Bundle').exists(),false);
     expect(await job.list().toList(),isEmpty);
   }
 });
}
