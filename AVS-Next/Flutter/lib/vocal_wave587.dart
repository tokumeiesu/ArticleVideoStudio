import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'vocal_pitch588.dart';

// Input is canonical stereo PCM16 from padVocalWave585. Fixed 50 ms bins.
Map<String,dynamic> vocalPeaks587(Uint8List wav){
 if(wav.length<48)throw const FormatException('波形データなし');final b=ByteData.sublistView(wav),rate=b.getUint32(24,Endian.little),channels=b.getUint16(22,Endian.little),length=b.getUint32(40,Endian.little);
 if(rate<8000||rate>48000||channels!=2||length!=wav.length-44||length%4!=0)throw const FormatException('波形PCM形式');
 final frames=length~/4,step=rate~/20,peaks=<int>[];
 for(var start=0;start<frames;start+=step){var peak=0;for(var i=start;i<math.min(start+step,frames);i++){peak=math.max(peak,math.max(b.getInt16(44+i*4,Endian.little).abs(),b.getInt16(46+i*4,Endian.little).abs()));}peaks.add((peak*255/32768).round());}
 return {'seconds':frames/rate,'step':step/rate,'peaks':peaks,'pitch588':vocalPitch588(b,rate,frames,step)};
}
class VocalEnvelope587 {
 const VocalEnvelope587(this.seconds,this.step,this.peaks,{this.pitch=const []});final double seconds,step;final List<int> peaks;final List<int?> pitch;
}
Future<VocalEnvelope587?> readVocalEnvelope587(String path,String hash)async{
 try{final f=File('${File(path).parent.path}/vocal-receipt.json');if(!await f.exists()||await f.length()>65536)return null;final raw=jsonDecode(await f.readAsString());if(raw is! Map||raw['source_sha256']!=hash||raw['wave587'] is! Map)return null;final w=raw['wave587'] as Map,s=(w['seconds'] as num).toDouble(),step=(w['step'] as num).toDouble(),p=w['peaks'];if(!s.isFinite||s<=0||s>181||!step.isFinite||step<0.049||step>0.051||p is! List||p.isEmpty||p.length>3700||p.any((v)=>v is! int||v<0||v>255)||(p.length*step-s).abs()>0.051)return null;final pitch=w['pitch588'];final parsed=pitch is List&&pitch.length==p.length&&pitch.every((v)=>v==null||(v is int&&v>=3000&&v<=10000))?List<int?>.unmodifiable(pitch.cast<int?>()):const <int?>[];return VocalEnvelope587(s,step,List<int>.unmodifiable(p.cast<int>()),pitch:parsed);}catch(_){return null;}
}
