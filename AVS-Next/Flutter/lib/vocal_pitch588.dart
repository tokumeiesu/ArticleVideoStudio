import 'dart:math' as math;
import 'dart:typed_data';

/// YIN-style normalized difference estimator, 8 kHz analysis signal.
/// Returns MIDI cents (A4 = 6900), not the requested score pitch.
/// Quiet, aperiodic or incomplete frames produce null.
int? estimateVocalPitch588(Float64List samples, int offset) {
 const width=200, minLag=7, maxLag=160;
 if(offset<0 || offset+width+maxLag>samples.length)return null;
 var energy=0.0,mean=0.0;
 for(var j=0;j<width;j++){mean+=samples[offset+j];}
 mean/=width;
 for(var j=0;j<width;j++){final v=samples[offset+j]-mean;energy+=v*v;}
 if(energy/width<0.000025)return null;
 final diff=Float64List(maxLag+1);diff[0]=1;
 var total=0.0;int? minimum;
 for(var lag=1;lag<=maxLag;lag++){
  var d=0.0;
  for(var j=0;j<width;j++){final v=samples[offset+j]-samples[offset+j+lag];d+=v*v;}
  total+=d;diff[lag]=total>1e-12?d*lag/total:1.0;
  if(lag>=minLag&&minimum==null&&diff[lag]<0.15){minimum=lag;}
  else if(minimum!=null){if(diff[lag]<diff[minimum]){minimum=lag;}else{break;}}
 
 }
 // Choose the first sufficiently periodic minimum, not a later octave.
 if(minimum!=null){
  final lag=minimum;
  var refined=lag.toDouble();
  if(lag>minLag&&lag<maxLag){final a=diff[lag-1],b=diff[lag],c=diff[lag+1],den=a-2*b+c;if(den>1e-12)refined+=(0.5*(a-c)/den).clamp(-0.5,0.5).toDouble();}
  final hz=8000/refined;
  if(!hz.isFinite||hz<50||hz>1150)return null;
  return (6900+1200*math.log(hz/440)/math.ln2).round();
 }
 return null;
}

/// Same bins as the envelope; average source frames into an 8 kHz channel.
/// Choose the higher-energy stereo channel per bin to avoid phase cancellation.
List<int?> vocalPitch588(ByteData pcm,int rate,int frames,int step){
 if(rate<8000||rate>48000||frames<1||step<1||pcm.lengthInBytes!=44+frames*4)throw const FormatException('ピッチ解析PCM形式');
 final count=frames*8000~/rate,left=Float64List(count),right=Float64List(count);
 for(var i=0;i<count;i++){
  final a=i*rate~/8000,b=(i+1)*rate~/8000;var l=0.0,r=0.0;
  for(var j=a;j<b;j++){l+=pcm.getInt16(44+j*4,Endian.little);r+=pcm.getInt16(46+j*4,Endian.little);}
  left[i]=l/((b-a)*32768);right[i]=r/((b-a)*32768);
 }
 final result=<int?>[];
 for(var start=0;start<frames;start+=step){
  final center=((start+math.min(step,frames-start)/2)*8000/rate).round(),offset=center-180;
  if(offset<0||offset+360>count){result.add(null);continue;}
  var l=0.0,r=0.0;for(var j=offset;j<offset+360;j++){l+=left[j]*left[j];r+=right[j]*right[j];}
  result.add(estimateVocalPitch588(l>=r?left:right,offset));
 }
 return result;
}
