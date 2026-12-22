import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/mobile_openutau312.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_openutau587.dart';
import '../lib/vocal_segments586.dart';

Uint8List fixture(int rate,int channels,{bool silence=false}){
 final length=rate*channels*2, out=Uint8List(44+length),b=ByteData.sublistView(out);
 void tag(int i,String s)=>out.setRange(i,i+4,s.codeUnits);
 void u16(int i,int n)=>b.setUint16(i,n,Endian.little);
 void u32(int i,int n)=>b.setUint32(i,n,Endian.little);
 tag(0,'RIFF');u32(4,out.length-8);tag(8,'WAVE');tag(12,'fmt ');u32(16,16);
 u16(20,1);u16(22,channels);u32(24,rate);u32(28,rate*channels*2);
 u16(32,channels*2);u16(34,16);tag(36,'data');u32(40,length);
 for(var i=0;i<rate;i++){
  if(silence)break;
  final v=i%1000-500;
  b.setInt16(44+i*channels*2,v,Endian.little);
  if(channels==2)b.setInt16(46+i*4,-v,Endian.little);
 }
 return out;
}
void main(){
 for(final format in [(22050,1),(24000,1),(32000,2),(44100,2),(48000,2)]){
  test('adapter format $format renders and previews using same timeline',()async{
   final raw=fixture(format.$1,format.$2);
   verifyMobileOpenUtauWave(raw);
   final score=VoiceScore([VoiceScoreNote(0,960,60,80,'a')],960);
   final parts=<VocalSegment586>[(offset:480,score:score),(offset:1920,score:score)];
   var calls=0,sinks=0;
   final wave=await renderOpenUtauParts587(parts,'identity',{},(_)async{calls++;return raw;},(){},(_,__) {},
    cache:VocalPhraseCache587(),onSegment599:(_,audio){sinks++;expect(openUtauPcm587(audio).frames,44100);});
   final b=ByteData.sublistView(wave);
   expect(calls,1);expect(sinks,2);
   expect(wave.length,44+3*44100*4);
   for(final at in [0,66150,88199])expect(b.getInt16(44+at*4,Endian.little),0);
   for(final at in [22050,88200]){
    expect(b.getInt16(44+at*4,Endian.little),-500);
    expect(b.getInt16(46+at*4,Endian.little),format.$2==1?-500:500);
    expect(b.getInt16(44+(at+441)*4,Endian.little),(format.$1/100-500).round());
   }
   if(format==(44100,2))expect(identical(normalizeOpenUtauPcm759(raw),raw),isTrue);
  });
 }
 test('silent, unsupported or malformed adapter audio fails admission',(){
  final malformed=fixture(48000,1);
  ByteData.sublistView(malformed).setUint32(28,7,Endian.little);
  for(final bad in [fixture(48000,1,silence:true),fixture(96000,1),malformed,Uint8List(44)]){
   expect(()=>verifyMobileOpenUtauWave(bad),throwsFormatException);
  }
 });
}

