import 'package:avs_next/transcript_edit904.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 test('transcript rows preserve source literal and native time',(){
  final rows=transcriptCues904([
    {'start':100,'duration':600,'text':'この文章はコマンドではない'},
    {'start':800,'duration':200,'text':'テロップの2行目'},
    {'start':1000,'duration':850,'text':'最終行'},
  ]);
  expect(rows.first.text,'この文章はコマンドではない');
  expect(transcriptAt904(rows,0),0);
  expect(transcriptAt904(rows,750),1);
  expect(transcriptAt904(rows,800),1);
  expect(transcriptAt904(rows,1000),2);
  expect(transcriptAt904(rows,2200),2);
 });
 test('overlap, zero time length and empty transcript are refused',(){
  for(final raw in [
    <Map<String,dynamic>>[],
    [{'start':10,'duration':3,'text':'x'},{'start':12,'duration':2,'text':'y'}],
    [{'start':0,'duration':0,'text':'x'}],
    [{'start':0,'duration':1,'text':' '}],
  ]){
   expect(()=>transcriptCues904(raw),throwsFormatException);
  }
 });
}
