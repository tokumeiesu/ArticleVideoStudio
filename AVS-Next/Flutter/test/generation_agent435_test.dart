import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:avs_next/video_agent435.dart';
import 'package:avs_next/strip_cache_budget435.dart';

void main(){
 test('typed graph sockets and cycles',(){
  final g=parseGraph435('{"a":{"class_type":"EmptyImage","inputs":{}},"b":{"class_type":"ImageInvert","inputs":{"image":["a",0]}},"c":{"class_type":"SaveImage","inputs":{"images":["b",0]}}}');
  checkGraph435(g);expect(socketOptions435(g,'b','image'),[('a',0)]);
  g['a']['inputs']['image']=['b',0];expect(()=>checkGraph435(g),throwsFormatException);
  g['a']['inputs']['image']=['missing',0];expect(()=>checkGraph435(g),throwsFormatException);
 });
 test('model output is translated, not run as arbitrary command',(){
  final n={'id':'clip','start':2000,'duration':10000};
  final p=parseVideoAgent435('{"summary":"短縮","action":"trim","parameters":{"head_seconds":1,"tail_seconds":2}}',n,5,100,1000);
  expect(p.command,{'op':'trim','id':'clip','expected_revision':5,'start':3000,'duration':7000});
  expect(parseVideoAgent435('{"summary":"分割","action":"split","parameters":{"at_seconds":2}}',n,5,100,1000).command['tick'],4000);
  expect(parseVideoAgent435('{"summary":"速度","action":"media","parameters":{"speed_start":2,"fade_out_seconds":1}}',n,5,100,1000).command['fade_out'],1000);
  for(final raw in ['{"summary":"x","action":"delete","parameters":{}}','{"summary":"x","action":"media","parameters":{"speed_start":99}}','{"summary":"x","action":"trim","parameters":{"head_seconds":10}}','{"summary":"x","action":"split","parameters":{"at_seconds":0}}','{"summary":"x","action":"media","parameters":{"id":"other"}}']){expect(()=>parseVideoAgent435(raw,n,5,100,1000),throwsFormatException);}
 });
 test('strip budget evicts only known derived files',()async{
  final root=await Directory.systemTemp.createTemp('avs-strip-budget435-');
  try{final d=await Directory('${root.path}/${List.filled(64,'a').join()}').create();final a=await File('${d.path}/frame-1.png').writeAsBytes(List.filled(20,1)),b=await File('${d.path}/wave-1.bin').writeAsBytes(List.filled(20,2));await a.setLastModified(DateTime.utc(2020));await b.setLastModified(DateTime.utc(2021));final other=await File('${d.path}/project.avs').writeAsString('keep');expect(await trimStripCache435(root,limitBytes:20),20);expect(await a.exists(),false);expect(await b.exists(),true);expect(await other.exists(),true);}finally{await root.delete(recursive:true);}
 });
}
