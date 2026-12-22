import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/vocal_pitch588.dart';
import '../lib/vocal_wave587.dart';

Uint8List tone588(int rate,double hz,{bool rightOnly=false,bool opposite=false}){
 final frames=rate~/2,w=Uint8List(44+frames*4),b=ByteData.sublistView(w);
 b.setUint32(24,rate,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(40,frames*4,Endian.little);
 for(var i=0;i<frames;i++){
  final v=i<rate~/4?(12000*math.sin(2*math.pi*hz*i/rate)).round():0;
  b.setInt16(44+i*4,rightOnly?0:v,Endian.little);b.setInt16(46+i*4,opposite?-v:v,Endian.little);
 }
 return w;
}
void main(){
 test('actual tones at multiple sample rates, including right-only and phase inverted stereo',(){
  for(final rate in [8000,24000,44100,48000]){
   for(final hz in [110.0,220.0,440.0,880.0]){
    final expected=6900+1200*math.log(hz/440)/math.ln2;
    for(final mode in [0,1,2]){
     final r=vocalPeaks587(tone588(rate,hz,rightOnly:mode==1,opposite:mode==2)),p=r['pitch588'] as List;
     expect(p.length,(r['peaks'] as List).length);
     for(final v in p.take(4)){expect(v,isNotNull);expect(v as int,closeTo(expected,35));}
     expect(p.skip(5).every((v)=>v==null),isTrue);
    }
   }
  }
 });
 test('silence and constant offset do not invent score pitch',(){
  expect(estimateVocalPitch588(Float64List(400),0),isNull);
  expect(estimateVocalPitch588(Float64List.fromList(List<double>.filled(400,0.4)),0),isNull);
  expect(estimateVocalPitch588(Float64List(100),0),isNull);
 });
 test('receipts preserve old waveform, reject malformed pitch and wrong identity',()async{
  final dir=await Directory.systemTemp.createTemp('vocal588-');
  try{
   final f=File('${dir.path}/vocal-receipt.json'),path='${dir.path}/render.opus';
   Future<void> write(Map<String,dynamic> w)async{await f.writeAsString(jsonEncode({'source_sha256':'source','wave587':w}));}
   final base=<String,dynamic>{'seconds':0.1,'step':0.05,'peaks':[30,40]};
   await write(base);expect((await readVocalEnvelope587(path,'source'))!.pitch,isEmpty);
   await write({...base,'pitch588':[6900,null]});expect((await readVocalEnvelope587(path,'source'))!.pitch,[6900,null]);
   await write({...base,'pitch588':[6900,99999]});final old=(await readVocalEnvelope587(path,'source'))!;expect(old.pitch,isEmpty);expect(old.peaks,[30,40]);
   expect(await readVocalEnvelope587(path,'different'),isNull);
  }finally{await dir.delete(recursive:true);}
 });
}
