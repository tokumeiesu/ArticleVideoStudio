import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' show sha256;
import 'generation_analysis.dart';
import 'vocal_openutau587.dart';
import 'vocal_segments586.dart';
import 'voice_score295.dart';

// Audition only, never a project render or an export source. Strip host tails.
GeneratedAudio470 vocalAudition598(Uint8List wav,VoiceScore score,{required bool openUtau}){
 score.validate();
 if(!openUtau){verifyVoiceScoreWave(score,wav);return GeneratedAudio470.checked(wav,'vocal598','生成済み区間を試聴',24000,1,score.ticks*25);}
 final pcm=openUtauPcm587(wav),frames=(score.ticks*44100/960).round();
 if(pcm.frames<frames)throw const FormatException('試聴音声が短すぎます');
 final out=Uint8List(44+frames*4),b=ByteData.sublistView(out);
 void tag(int i,String s)=>out.setRange(i,i+4,s.codeUnits);
 tag(0,'RIFF');b.setUint32(4,out.length-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);tag(36,'data');b.setUint32(40,frames*4,Endian.little);
 out.setRange(44,out.length,wav,pcm.offset);
 if(!Uint8List.sublistView(out,44).any((v)=>v!=0))throw const FormatException('試聴音声が無音です');
 return GeneratedAudio470.checked(out,'vocal598','生成済み区間を試聴',44100,2,frames);
}
// A receipt is written by the reviewed Python host only after WAV validation.
// Reading while the producer is writing is harmless: reject incomplete pairs.
typedef VocalReceipt603=({Uint8List raw,GeneratedAudio470 audio});
Future<GeneratedAudio470?> readVocalAudition598(String directory,String bundle,VoiceScore score)async=>(await readVocalReceipt603(directory,bundle,score))?.audio;
Future<VocalReceipt603?> readVocalReceipt603(String directory,String bundle,VoiceScore score)=>Isolate.run(()=>_readVocalReceipt603(directory,bundle,score));
Future<VocalReceipt603?> _readVocalReceipt603(String directory,String bundle,VoiceScore score)async{
 try{
  final f=File('$directory/receipt.json'),wav=File('$directory/singing.wav');
  if(!await f.exists()||await f.length()>512*1024||!await wav.exists()||await wav.length()>44100*4*32+65536)return null;
  final receipt=jsonDecode(await f.readAsString());if(receipt is! Map||receipt['schema']!=1||receipt['bundleManifestSha256']!=bundle||receipt['wav'] is! Map)return null;
  final data=await wav.readAsBytes(),info=receipt['wav'] as Map;
  if(info['sha256']!=sha256.convert(data).toString()||info['frames']!=openUtauPcm587(data).frames)return null;
  return (raw:data,audio:vocalAudition598(data,score,openUtau:true));
 }catch(_){return null;}
}

Future<Uint8List> renderDesktopOpenUtauMidi808(List<VocalSegment586> parts,String bundle,Map<String,dynamic> config,
 Future<VocalReceipt603?> Function(int) read,void Function() check,void Function(int,int) report)async{
 final index=Map<VoiceScore,int>.identity();
 for(var i=0;i<parts.length;i++){index[parts[i].score]=i;}
 final wav=await renderOpenUtauParts587(parts,'desktop-midi808:$bundle',config,(score)async{
  check();final ordinal=index[score];if(ordinal==null)throw StateError('Missing OpenUtau MIDI phrase index');
  final receipt=await read(ordinal);check();
  if(receipt==null)throw StateError('Missing or invalid OpenUtau MIDI phrase $ordinal');
  return receipt.raw;
 },check,report);
 verifyAssembledOpenUtau807(wav,parts.last.offset+parts.last.score.ticks);
 return wav;
}
