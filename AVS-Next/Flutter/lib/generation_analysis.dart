import 'dart:typed_data';
import 'core.dart';
import 'reference_media.dart';

const comfyJob='ai.internalWorkflowValidation',mediaAnalysisJob='ai.mediaAnalysis';
class GeneratedImage {
 const GeneratedImage(this.image,this.promptId,this.prompt,{this.workflow468=false,this.sink558});
 final String? sink558;
 final bool workflow468;
 final ReferencePreview image;final String promptId,prompt;
}
class GeneratedAudio470 {
 const GeneratedAudio470(this.bytes,this.promptId,this.label,this.rate,this.channels,this.frames,{this.sink559});
 final String? sink559;
 final Uint8List bytes;final String promptId,label;final int rate,channels,frames;
 double get seconds=>frames/rate;
 static GeneratedAudio470 checked(Uint8List bytes,String id,String label,int rate,int channels,int frames,{String? sink559}){
  if(rate<8000||rate>48000||channels<1||channels>2||frames<1||frames>rate*180||bytes.length!=44+frames*channels*2||label.trim().isEmpty||label.length>80)throw const FormatException('AUDIO出力サイズ不正');
  final d=ByteData.sublistView(bytes);String tag(int i)=>String.fromCharCodes(bytes.sublist(i,i+4));
  if(tag(0)!='RIFF'||tag(8)!='WAVE'||tag(12)!='fmt '||tag(36)!='data'||d.getUint32(4,Endian.little)!=bytes.length-8||d.getUint32(16,Endian.little)!=16||d.getUint16(20,Endian.little)!=1||d.getUint16(22,Endian.little)!=channels||d.getUint32(24,Endian.little)!=rate||d.getUint32(28,Endian.little)!=rate*channels*2||d.getUint16(32,Endian.little)!=channels*2||d.getUint16(34,Endian.little)!=16||d.getUint32(40,Endian.little)!=bytes.length-44)throw const FormatException('AUDIO WAVヘッダー不一致');
  return GeneratedAudio470(bytes,id,label,rate,channels,frames,sink559:sink559);
 }
}
class GeneratedVideo443 {const GeneratedVideo443(this.bytes,this.promptId,this.prompt,this.durationMs,{this.sink559,this.label559='生成動画'});final String? sink559;final String label559;final Uint8List bytes;final String promptId,prompt;final int durationMs;}
List<Json> parseTranscript(Object? raw,double duration){
 if(raw is! Map||raw['segments'] is! List||(raw['segments'] as List).length>1000||!duration.isFinite||duration<=0||duration>600)throw const FormatException('文字起こし応答不正');
 final result=<Json>[];int chars=0;for(final s in raw['segments']){if(s is! Map||s['start'] is! num||s['end'] is! num||s['text'] is! String)throw const FormatException('区間形式不正');final a=(s['start'] as num).toDouble(),b=(s['end'] as num).toDouble(),t=(s['text'] as String).trim();chars+=t.length;if(!a.isFinite||!b.isFinite||a<0||b<=a||b>duration+.1||t.length>4000||chars>60000||t.contains('\u0000'))throw const FormatException('文字起こし区間不正');if(t.isNotEmpty&&a<duration)result.add({'start':a,'end':b.clamp(0.0,duration).toDouble(),'text':t});}
 result.sort((a,b)=>(a['start'] as num).compareTo(b['start'] as num));return result;
}
String transcriptSrt(List<Json> segments){String stamp(num t){final ms=(t*1000).round();String n(int v,int w)=>v.toString().padLeft(w,'0');return '${n(ms~/3600000,2)}:${n(ms~/60000%60,2)}:${n(ms~/1000%60,2)},${n(ms%1000,3)}';}return [for(var i=0;i<segments.length;i++)'${i+1}\n${stamp(segments[i]['start'])} --> ${stamp(segments[i]['end'])}\n${(segments[i]['text'] as String).replaceAll(RegExp(r'[\r\n]+'),' ')}'].join('\n\n')+'\n';}
class MediaAnalysisProposal {
 const MediaAnalysisProposal(this.id,this.path,this.revision,this.size,this.modified,this.analysis);
 final String id,path;final int revision,size,modified;final Json analysis;
 Json get command=>{'op':'set_media_analysis','id':id,'path':path,'analysis':analysis,'expected_revision':revision};
}
