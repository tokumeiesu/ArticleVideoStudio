import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/generation_analysis.dart';
import 'package:avs_next/generated_audio_preview470.dart';
Uint8List wave471(int frames,{int rate=8000,int channels=1}){
 final b=Uint8List(44+frames*channels*2),d=ByteData.sublistView(b);
 void tag(int i,String text)=>b.setRange(i,i+4,text.codeUnits);
 tag(0,'RIFF');tag(8,'WAVE');tag(12,'fmt ');tag(36,'data');d.setUint32(4,b.length-8,Endian.little);d.setUint32(16,16,Endian.little);d.setUint16(20,1,Endian.little);d.setUint16(22,channels,Endian.little);d.setUint32(24,rate,Endian.little);d.setUint32(28,rate*channels*2,Endian.little);d.setUint16(32,channels*2,Endian.little);d.setUint16(34,16,Endian.little);d.setUint32(40,b.length-44,Endian.little);return b;
}
void main(){
 test('three minute WAV accepted; boundary and wrong header rejected',(){const frames=8000*180;final b=wave471(frames);expect(GeneratedAudio470.checked(b,'id','audio',8000,1,frames).seconds,180);expect(()=>GeneratedAudio470.checked(wave471(frames+1),'id','audio',8000,1,frames+1),throwsFormatException);b[40]^=1;expect(()=>GeneratedAudio470.checked(b,'id','audio',8000,1,frames),throwsFormatException);});
 test('preview conversion preserves stereo and duplicates mono',(){for(final ch in [1,2]){final b=wave471(2,channels:ch),d=ByteData.sublistView(b);d.setInt16(44,16384,Endian.little);if(ch==2)d.setInt16(46,-16384,Endian.little);final out=ByteData.sublistView(previewPcm471(GeneratedAudio470.checked(b,'id','audio',8000,ch,2)));expect(out.lengthInBytes,16);expect(out.getFloat32(0,Endian.little),.5);expect(out.getFloat32(4,Endian.little),ch==1 ? 0.5 : -0.5);expect(out.getFloat32(8,Endian.little),0);}});
}
