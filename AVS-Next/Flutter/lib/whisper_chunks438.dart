import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'core.dart';
import 'generation_analysis.dart';

const asrRate438=16000;
const asrMaxSeconds438=3600;
/// Exact sample partitions. Prefer the middle of a quiet region within the
/// last 30 seconds of each window; never skip or duplicate samples.
List<(int,int)> whisperWindows438(int frames,List<Json> silence){
 if(frames<1600||frames>asrRate438*asrMaxSeconds438)throw const FormatException('文字起こしは0.1秒～60分に対応します');
 const max=240*asrRate438,minTail=1600,search=30*asrRate438;
 final result=<(int,int)>[];var start=0;
 while(start<frames){
  var end=frames;
  if(frames-start>max){
   final upper=(start+max).clamp(start+minTail,frames-minTail).toInt();
   end=upper;var best=-1;
   for(final s in silence){final a=s['start'],b=s['end'];if(a is! num||b is! num||!a.isFinite||!b.isFinite||b<=a)continue;
    final mid=((a+b)*asrRate438/2).round();if(mid>=upper-search&&mid<=upper&&mid>best)best=mid;
   }
   if(best>=0)end=best;
  }
  result.add((start,end));start=end;
 }
 return result;
}

// Only exact PCM zero is proof here. Do not infer silence from low volume,
// change Whisper's input, or stretch a short recognition to the waveform end.
Future<int> _whisperTailFence832(RandomAccessFile input,int start,int end,void Function() check)async{
 const minimum=asrRate438~/2;
 var pos=end;
 while(pos>start){
  check();
  final from=(pos-8192).clamp(start,pos).toInt(),expected=(pos-from)*2;
  await input.setPosition(44+from*2);
  final bytes=await input.read(expected);
  if(bytes.length!=expected)throw const FormatException('Incomplete PCM tail');
  for(var i=bytes.length-2;i>=0;i-=2){
   if(bytes[i]!=0||bytes[i+1]!=0){
    final last=from+i~/2+1;
    return end-last>=minimum?last:end;
   }
  }
  pos=from;
 }
 return start;
}

Future<(String,List<Json>)> transcribeChunks438(Directory job,List<Json> silence,{required Future<(String,Object?)> Function(Directory) infer,required void Function() check,required void Function(int,int) progress})async{
 final input=await File('${job.path}/audio.wav').open();
 try{
  final head=await input.read(44);if(head.length!=44)throw const FormatException('PCMヘッダー不足');
  final h=ByteData.sublistView(head);String tag(int offset)=>ascii.decode(head.sublist(offset,offset+4));
  int u16(int o)=>h.getUint16(o,Endian.little);int u32(int o)=>h.getUint32(o,Endian.little);
  final size=u32(40);
  if(tag(0)!='RIFF'||tag(8)!='WAVE'||tag(12)!='fmt '||u32(16)!=16||u16(20)!=1||u16(22)!=1||u32(24)!=asrRate438||u32(28)!=32000||u16(32)!=2||u16(34)!=16||tag(36)!='data'||size.isOdd||u32(4)!=36+size||await input.length()!=44+size)throw const FormatException('Core PCM形式不正');
  final windows=whisperWindows438(size~/2,silence);final segments=<Json>[];String? model;var bytes=0;
  for(var i=0;i<windows.length;i++){
   check();final (start,end)=windows[i];final dir=await job.createTemp('chunk-');
   try{
    final out=await File('${dir.path}/audio.wav').open(mode:FileMode.write);
    try{
     final chunkBytes=(end-start)*2;final copy=Uint8List.fromList(head);final b=ByteData.sublistView(copy);b.setUint32(4,36+chunkBytes,Endian.little);b.setUint32(40,chunkBytes,Endian.little);await out.writeFrom(copy);await input.setPosition(44+start*2);
     var remaining=chunkBytes;while(remaining>0){check();final data=await input.read(remaining>65536?65536:remaining);if(data.isEmpty)throw const FormatException('PCMが途中で終了しました');await out.writeFrom(data);remaining-=data.length;}
    }finally{await out.close();}
    check();final result=await infer(dir);check();if(model!=null&&model!=result.$1)throw StateError('処理中にWhisperモデルが変更されました');model=result.$1;
    final rows=parseTranscript(result.$2,(end-start)/asrRate438);
    final fence=rows.isEmpty?end:await _whisperTailFence832(input,start,end,check);
    for(final row in rows){
     final cueStart=(row['start'] as num)+start/asrRate438;
     final cueEnd=((row['end'] as num)+start/asrRate438).clamp(0.0,fence/asrRate438).toDouble();
     if(cueEnd<=cueStart)continue;
     final text=row['text'] as String;bytes+=utf8.encode(text).length;
     if(segments.length>=6000||bytes>1440000)throw const FormatException('長時間文字起こしの保存容量上限');
     segments.add({'start':cueStart,'end':cueEnd,'text':text});
    }
    progress(i+1,windows.length);
   }finally{await dir.delete(recursive:true);}
  }
  check();return (model??'',segments);
 }finally{await input.close();}
}
