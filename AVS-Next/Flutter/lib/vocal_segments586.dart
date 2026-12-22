import 'dart:typed_data';
import 'dart:convert';
import 'voice_score295.dart';

// Keep each engine's validated short score contract, while preserving the
// absolute 960-ticks/sec source clock across chunks and silent intervals.
const vocalLimitSeconds586=160;
const vocalLimitNotes586=1024;
typedef VocalSegment586=({int offset,VoiceScore score});
List<VocalSegment586> splitVocalScore586(Map<String,dynamic> score,int track,int channel,{int minNoteTicks=speechMinNoteTicks775}){
 final ppq=score['ppq'] as int,end=score['end'] as int;
 if(ppq<1||ppq>32767||end<1||end>100000000)throw const FormatException('歌唱譜面の範囲');
 final tempos=(score['tempos'] as List).cast<Map>();
 if(tempos.length>4096)throw const FormatException('テンポ数上限');
 var previous=-1;for(final t in tempos){final a=t['tick'] as int,u=t['us'] as int;if(a<0||a<previous||u<1||u>0xffffff)throw const FormatException('テンポ不正');previous=a;}
 int clock(int tick){if(tick<0||tick>end)throw const FormatException('音符の範囲');var at=0,us=500000;double seconds=0;for(final t in tempos){final a=t['tick'] as int;if(a>tick)break;seconds+=(a-at)*us/1000000/ppq;at=a;us=t['us'] as int;}seconds+=(tick-at)*us/1000000/ppq;if(!seconds.isFinite||seconds>vocalLimitSeconds586)throw const FormatException('歌唱は最大160秒');return (seconds*960).round();}
 clock(end);
 final rows=(score['notes'] as List).cast<Map>().where((n)=>n['track']==track&&n['channel']==channel).toList()..sort((a,b)=>(a['start'] as int).compareTo(b['start'] as int));
 if(rows.isEmpty||rows.length>vocalLimitNotes586)throw const FormatException('歌唱は1〜1024音符');
 final out=<VocalSegment586>[];var notes=<VoiceScoreNote>[],offset=0,sourceEnd=0,absoluteEnd=0;
 void flush(){if(notes.isEmpty)return;final part=VoiceScore(List.unmodifiable(notes),absoluteEnd-offset);part.validate(minNoteTicks:minNoteTicks);out.add((offset:offset,score:part));notes=<VoiceScoreNote>[];}
 for(final n in rows){final start=n['start'] as int,length=n['length'] as int,velocity=n['velocity'] as int;if(start<sourceEnd||length<1||velocity<1||velocity>127)throw const FormatException('単旋律・音符範囲');final a=clock(start),b=clock(start+length);if(a<absoluteEnd)throw const FormatException('音符時間の重複');if(notes.isNotEmpty&&(notes.length>=128||b-offset>28800||a-absoluteEnd>=240))flush();if(notes.isEmpty)offset=a;notes.add(VoiceScoreNote(a-offset,b-a,n['pitch'] as int,(velocity*100/127).round().clamp(1,100).toInt(),n['lyric'] as String,expression600:n['expression600'] is Map?Map<String,dynamic>.from(n['expression600'] as Map):null));sourceEnd=start+length;absoluteEnd=b;}
 flush();return out;
}
// Canonical mono PCM from every chunk is checked before assembly. The original
// rests are not rendered by the engines, and no partial result is published.
Future<Uint8List> renderVocalSegments586(List<VocalSegment586> parts,Future<Uint8List> Function(VoiceScore,void Function(int,int)) render,void Function() check,void Function(int,int) progress,{void Function(VoiceScore,Uint8List)? onPhrase598,void Function(VocalSegment586,Uint8List)? onSegment599})async{
 if(parts.isEmpty)throw const FormatException('歌唱区間なし');
 final ticks=parts.last.offset+parts.last.score.ticks,total=parts.fold<int>(0,(n,p)=>n+p.score.notes.length);
 if(ticks<1||ticks>vocalLimitSeconds586*960||total>vocalLimitNotes586)throw const FormatException('歌唱区間の範囲');
 final wave=Uint8List(44+ticks*50),b=ByteData.sublistView(wave);void tag(int i,String s)=>wave.setRange(i,i+4,ascii.encode(s));
 tag(0,'RIFF');b.setUint32(4,wave.length-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,1,Endian.little);b.setUint32(24,24000,Endian.little);b.setUint32(28,48000,Endian.little);b.setUint16(32,2,Endian.little);b.setUint16(34,16,Endian.little);tag(36,'data');b.setUint32(40,ticks*50,Endian.little);
 var done=0,end=0;
 for(final p in parts){check();p.score.validate();if(p.offset<end||p.offset+p.score.ticks>ticks)throw const FormatException('歌唱区間の重複');final bytes=await render(p.score,(a,_)=>progress(done+a.clamp(0,p.score.notes.length).toInt(),total));check();verifyVoiceScoreWave(p.score,bytes);onPhrase598?.call(p.score,bytes);onSegment599?.call(p,bytes);final start=44+p.offset*50;wave.setRange(start,start+p.score.ticks*50,bytes,44);end=p.offset+p.score.ticks;done+=p.score.notes.length;progress(done,total);}
 check();return wave;
}

// Talk models synthesize each note independently. Coalesce across rests so
// model loading/verification runs once per bounded batch, not each phrase.
List<VocalSegment586> speechBatches604(List<VocalSegment586> parts){
 final out=<VocalSegment586>[];var offset=0,end=0,notes=<VoiceScoreNote>[];
 void flush(){if(notes.isEmpty)return;final score=VoiceScore(List.unmodifiable(notes),end-offset);score.validate();out.add((offset:offset,score:score));notes=<VoiceScoreNote>[];}
 for(final p in parts){for(final n in p.score.notes){final start=p.offset+n.start,z=start+n.length;if(notes.isNotEmpty&&(notes.length>=128||z-offset>28800))flush();if(notes.isEmpty)offset=start;notes.add(VoiceScoreNote(start-offset,n.length,n.midi,n.intensity,n.lyric));end=z;}}
 flush();return out;
}
