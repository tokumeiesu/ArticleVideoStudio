import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/vocal_audition598.dart';
import 'package:avs_next/vocal_openutau587.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String,dynamic> sample()=>{'ppq':480,'end':32000,'tempos':[{'tick':0,'us':500000}], 'notes':[
 for(final offset in [0,30240])for(var i=0;i<3;i++){'start':offset+i*480,'length':480,'track':0,'channel':0,'velocity':105,'pitch':60+i,'lyric':['あ','い','う'][i]},
]};
Uint8List wave(){
 final frames=66150,bytes=Uint8List(44+frames*4),b=ByteData.sublistView(bytes);
 void tag(int o,String s)=>bytes.setRange(o,o+s.length,s.codeUnits);
 tag(0,'RIFF');b.setUint32(4,bytes.length-8,Endian.little);tag(8,'WAVEfmt ');b.setUint32(16,16,Endian.little);
 b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);
 b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);
 tag(36,'data');b.setUint32(40,frames*4,Endian.little);bytes.fillRange(44,bytes.length,1);return bytes;
}
void main(){
 test('desktop batch uses the same timeline as mobile and reads validated phrase receipts',()async{
  final parts=mobileOpenUtauMidiParts807(sample(),0,0),config={'singer':'fixture','phonemizer':'fixture','source':'local','license':'test fixture'};
  final batch=desktopOpenUtauMidiBatch808(parts,config);
  expect(parts.map((p)=>p.offset),[0,30240]);
  expect(batch.map((p)=>p['track']),[0,0]);
  expect(batch.map((p)=>p['score']['end']),[1440,1440]);
  final temp=await Directory.systemTemp.createTemp('openutau808-fixture-');
  addTearDown(()=>temp.delete(recursive:true));
  final hash='a'*64,raw=wave(),touched=<int>[];
  for(var i=0;i<parts.length;i++){
   final d=Directory('${temp.path}/phrase-$i');await d.create();
   await File('${d.path}/singing.wav').writeAsBytes(raw);
   await File('${d.path}/receipt.json').writeAsString(jsonEncode({'schema':1,'bundleManifestSha256':hash,'wav':{'frames':66150,'sha256':sha256.convert(raw).toString()}}));
  }
  Future<VocalReceipt603?> read(int i)async{touched.add(i);return readVocalReceipt603('${temp.path}/phrase-$i',hash,parts[i].score);}
  final out=await renderDesktopOpenUtauMidi808(parts,hash,config,read,(){},(a,b){});
  expect(touched,[0,1]);verifyAssembledOpenUtau807(out,31680);
  expect(out[44+2*44100*4],0);
  await File('${temp.path}/phrase-1/receipt.json').writeAsString('{}');
  await expectLater(renderDesktopOpenUtauMidi808(parts,hash,config,read,(){},(a,b){}),throwsStateError);
 });
}
