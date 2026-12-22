import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crypto/crypto.dart' show sha256;
import 'voice_score295.dart';
import 'vocal_segments586.dart';

// Short independent phrases: retain silence and avoid the mobile host's 128
// plan-entry cap (including rests). Prefer a rest boundary; never split notes.
List<VocalSegment586> openUtauParts587(List<VocalSegment586> source){
 final out=<VocalSegment586>[];
 for(final part in source){
  var group=<VoiceScoreNote>[],offset=0,end=0,previous=0;
  void flush(){if(group.isEmpty)return;final score=VoiceScore(List.unmodifiable(group),end-offset);score.validate(minNoteTicks:openUtauMinNoteTicks775);out.add((offset:part.offset+offset,score:score));group=<VoiceScoreNote>[];}
  for(final n in part.score.notes){
   if(n.length>7680)throw const FormatException('OpenUtauの1音符は最大8秒');
   if(group.isNotEmpty&&(n.start+n.length-offset>24000||group.length>=48||n.start-previous>=240))flush();
   if(group.isEmpty)offset=n.start;
   group.add(VoiceScoreNote(n.start-offset,n.length,n.midi,n.intensity,n.lyric,expression600:n.expression600));end=n.start+n.length;previous=end;
  }flush();
 }return out;
}
// Desktop USTX bridge uses exact fixed 120 BPM / PPQ480 ticks (960/sec).
Map<String,dynamic> openUtauMidi587(VoiceScore score)=>{'ppq':480,'end':score.ticks,'tempos':[{'tick':0,'us':500000}],'programs':List<int>.filled(16,0),'notes':[for(var i=0;i<score.notes.length;i++){'id':i+1,'track':0,'channel':0,'start':score.notes[i].start,'length':score.notes[i].length,'pitch':score.notes[i].midi,'velocity':(score.notes[i].intensity*127/100).round().clamp(1,127).toInt(),'lyric':score.notes[i].lyric,if(score.notes[i].expression600!=null)'expression600':score.notes[i].expression600}]};
// Standalone mobile DAW rendering uses the same phrase bounds and source
// timeline as the clip route, instead of a single <=30s/128-note request.
List<VocalSegment586> mobileOpenUtauMidiParts807(Map<String,dynamic> score,int track,int channel)=>
 openUtauParts587(splitVocalScore586(score,track,channel,minNoteTicks:openUtauMinNoteTicks775));
List<Map<String,dynamic>> mobileOpenUtauPlan807(VoiceScore score){
 score.validate(minNoteTicks:openUtauMinNoteTicks775);final result=<Map<String,dynamic>>[];var end=0;
 void add(int length,int pitch,String lyric,int intensity,[Map<String,dynamic>? expression]){if(length<1||length>7680||result.length>=128||lyric.length>32)throw const FormatException('OpenUtau歌唱区間の上限');result.add({'Length':length,'Pitch':pitch,'Lyric':lyric,'Intensity':intensity,if(expression!=null)'Expression':expression});}
 for(final n in score.notes){while(end<n.start){final gap=(n.start-end).clamp(1,7680).toInt();add(gap,60,'R',0);end+=gap;}add(n.length,n.midi,n.lyric,n.intensity,n.expression600);end=n.start+n.length;}return result;
}
int _frame587(int tick)=>(tick*44100/960).round();
// In-process, bounded LRU. Only verified official bundle identity + complete
// local phrase + phonemizer settings can hit. No cross-model or disk reuse.
class VocalPhraseCache587 {
 final _entries=LinkedHashMap<String,Uint8List>();int _bytes=0;
 static const maxBytes=24*1024*1024;
 String key(String identity,Map<String,dynamic> config,VoiceScore s)=>sha256.convert(utf8.encode(jsonEncode([identity,config,s.ticks,[for(final n in s.notes)[n.start,n.length,n.midi,n.intensity,n.lyric,if(n.expression600!=null)n.expression600]]]))).toString();
 Uint8List? get(String key){final v=_entries.remove(key);if(v!=null)_entries[key]=v;return v;}
 void put(String key,Uint8List bytes){if(bytes.length>maxBytes)return;final old=_entries.remove(key);_bytes-=old?.length??0;_entries[key]=bytes;_bytes+=bytes.length;while(_bytes>maxBytes){_bytes-=_entries.remove(_entries.keys.first)!.length;}}
}
final openUtauCache587=VocalPhraseCache587();
const openUtauMaxWave759=48000*4*32+65536;
// Validate adapter PCM metadata before normalizing it for the common mixer.
void verifyOpenUtauSignal759(Uint8List wav){
 final pcm=_readOpenUtauPcm759(wav);
 final samples=Uint8List.sublistView(wav,pcm.offset,pcm.offset+pcm.frames*pcm.channels*2);
 if(!samples.any((v)=>v!=0))throw const FormatException('Silent OpenUtau PCM');
}
({int offset,int frames,int channels,int rate}) _readOpenUtauPcm759(Uint8List wav,{int maxSeconds=32}){
 if(wav.length<44||wav.length>48000*4*maxSeconds+65536)throw const FormatException('OpenUtau WAV容量');final b=ByteData.sublistView(wav);String tag(int i)=>ascii.decode(wav.sublist(i,i+4));
 if(tag(0)!='RIFF'||tag(8)!='WAVE'||b.getUint32(4,Endian.little)+8!=wav.length)throw const FormatException('OpenUtau WAV形式');
 var at=12;int? data,length;var channels=0,rate=0;bool format=false;
 while(at+8<=wav.length){final n=b.getUint32(at+4,Endian.little),p=at+8;if(p+n+n%2>wav.length)throw const FormatException('OpenUtau WAV切断');if(tag(at)=='fmt '){if(format||n<16||b.getUint16(p,Endian.little)!=1||b.getUint16(p+14,Endian.little)!=16)throw const FormatException('OpenUtau PCM形式');channels=b.getUint16(p+2,Endian.little);rate=b.getUint32(p+4,Endian.little);if(channels<1||channels>2||!const {22050,24000,32000,44100,48000}.contains(rate)||b.getUint16(p+12,Endian.little)!=channels*2||b.getUint32(p+8,Endian.little)!=rate*channels*2)throw const FormatException('OpenUtau PCM format');format=true;}if(tag(at)=='data'){if(data!=null||n<2||n%2!=0)throw const FormatException('OpenUtau PCM範囲');data=p;length=n;}at=p+n+n%2;}
 if(at!=wav.length||!format||data==null||length==null||length%(channels*2)!=0||length~/(channels*2)>rate*maxSeconds)throw const FormatException('OpenUtau WAV構造');return(offset:data,frames:length~/(channels*2),channels:channels,rate:rate);
}
({int offset,int frames}) openUtauPcm587(Uint8List wav){
 final pcm=_readOpenUtauPcm759(wav);
 if(pcm.channels!=2||pcm.rate!=44100)throw const FormatException('Noncanonical OpenUtau PCM');
 return (offset:pcm.offset,frames:pcm.frames);
}
// The assembled song may be longer than a single native phrase. The separate
// completion admission verifies its canonical format and exact scheduled length.
void verifyAssembledOpenUtau807(Uint8List wav,int expectedTicks){
 if(expectedTicks<1||expectedTicks>vocalLimitSeconds586*960)throw const FormatException('OpenUtau assembled timeline out of range');
 final pcm=_readOpenUtauPcm759(wav,maxSeconds:vocalLimitSeconds586);
 if(pcm.channels!=2||pcm.rate!=44100||pcm.frames!=_frame587(expectedTicks))throw const FormatException('OpenUtau assembled PCM duration or format mismatch');
}
// Normalize each engine's PCM before preview, cache and assembly.
Uint8List normalizeOpenUtauPcm759(Uint8List wav){
 final pcm=_readOpenUtauPcm759(wav);
 if(pcm.channels==2&&pcm.rate==44100)return wav;
 final frames=(pcm.frames*44100/pcm.rate).round();
 if(frames<1||frames>44100*32)throw const FormatException('OpenUtau PCM duration');
 final a=ByteData.sublistView(wav),out=Uint8List(44+frames*4),b=ByteData.sublistView(out);
 void tag(int i,String s)=>out.setRange(i,i+4,s.codeUnits);
 void u16(int i,int n)=>b.setUint16(i,n,Endian.little);
 void u32(int i,int n)=>b.setUint32(i,n,Endian.little);
 tag(0,'RIFF');u32(4,out.length-8);tag(8,'WAVE');tag(12,'fmt ');u32(16,16);u16(20,1);u16(22,2);
 u32(24,44100);u32(28,176400);u16(32,4);u16(34,16);tag(36,'data');u32(40,frames*4);
 for(var i=0;i<frames;i++){
  final position=i*pcm.rate,left=position~/44100,right=math.min(left+1,pcm.frames-1),fraction=position%44100;
  for(var ch=0;ch<2;ch++){
   final source=pcm.channels==1?0:ch;
   int sample(int f)=>a.getInt16(pcm.offset+(f*pcm.channels+source)*2,Endian.little);
   b.setInt16(44+(i*2+ch)*2,((sample(left)*(44100-fraction)+sample(right)*fraction)/44100).round(),Endian.little);
  }
 }
 return out;
}
// Priority is a source-clock position, not a change to phrase boundaries.
// Current phrase first, then upcoming phrases, then already-passed phrases.
List<VocalSegment586> prioritizeVocalParts596(List<VocalSegment586> parts,int tick){
 final result=List<VocalSegment586>.of(parts);
 int group(VocalSegment586 p)=>p.offset<=tick&&tick<p.offset+p.score.ticks?0:p.offset>=tick?1:2;
 result.sort((a,b){final g=group(a).compareTo(group(b));if(g!=0)return g;return group(a)==2?b.offset.compareTo(a.offset):a.offset.compareTo(b.offset);});return result;
}
Future<Uint8List> renderOpenUtauParts587(List<VocalSegment586> parts,String identity,Map<String,dynamic> config,Future<Uint8List> Function(VoiceScore) render,void Function() check,void Function(int,int) progress,{VocalPhraseCache587? cache,Future<void> Function(List<VoiceScore>)? prepare589,int? priorityTick596,void Function(VoiceScore,Uint8List)? onPhrase598,void Function(VocalSegment586,Uint8List)? onSegment599})async{
 if(parts.isEmpty)throw const FormatException('歌唱区間なし');final ticks=parts.last.offset+parts.last.score.ticks,total=parts.fold<int>(0,(a,p)=>a+p.score.notes.length);if(ticks>160*960||ticks<1||total>1024)throw const FormatException('歌唱範囲');
 final frames=_frame587(ticks),wave=Uint8List(44+frames*4),b=ByteData.sublistView(wave);void tag(int i,String s)=>wave.setRange(i,i+4,ascii.encode(s));tag(0,'RIFF');b.setUint32(4,wave.length-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);tag(36,'data');b.setUint32(40,frames*4,Endian.little);
 // Pin existing hits for this job; prefetch only unique misses. The batch
 // worker writes outputs to disk, so missing phrases are not all held in RAM.
 final pinned589=<String,Uint8List>{};
 if(prepare589!=null){
  if(cache==null)throw ArgumentError('batch requires cache');
  final missing=<String,VoiceScore>{};
  var previous=0;
  for(final part in parts){check();part.score.validate(minNoteTicks:openUtauMinNoteTicks775);if(part.offset<previous)throw const FormatException('歌唱区間の重複');previous=part.offset+part.score.ticks;final key=cache.key(identity,config,part.score);final hit=cache.get(key);if(hit!=null){pinned589[key]=hit;onSegment599?.call(part,hit);}else{missing[key]=part.score;}}
  if(priorityTick596!=null){final ordered=<String,VoiceScore>{};for(final part in prioritizeVocalParts596(parts,priorityTick596)){final key=cache.key(identity,config,part.score);if(missing.containsKey(key))ordered.putIfAbsent(key,()=>part.score);}missing..clear()..addAll(ordered);}
  if(onPhrase598!=null&&pinned589.isNotEmpty){final first=priorityTick596==null?parts.first:prioritizeVocalParts596(parts,priorityTick596).first;final hit=pinned589[cache.key(identity,config,first.score)];if(hit!=null)onPhrase598(first.score,hit);}
  if(missing.isNotEmpty)await prepare589(missing.values.toList());check();
 }
 var done=0,end=0;
 for(final part in parts){check();part.score.validate(minNoteTicks:openUtauMinNoteTicks775);if(part.offset<end||part.offset+part.score.ticks>ticks)throw const FormatException('歌唱区間の重複');end=part.offset+part.score.ticks;}
 final renderOrder=priorityTick596==null?parts:prioritizeVocalParts596(parts,priorityTick596);
 for(final part in renderOrder){check();final key=cache?.key(identity,config,part.score);final hit=key==null?null:pinned589[key]??cache?.get(key);final input=hit??await render(part.score);check();final raw=normalizeOpenUtauPcm759(input);final pcm=openUtauPcm587(raw),a=_frame587(part.offset),z=_frame587(part.offset+part.score.ticks),count=z-a;
  // Hosts may include release tails. Copy only the scheduled interval; reject
  // unexpectedly short output rather than quietly losing a note.
  if(pcm.frames+1<count)throw const FormatException('OpenUtauの歌唱出力が短すぎます');final n=math.min(count,pcm.frames)*4;wave.setRange(44+a*4,44+a*4+n,raw,pcm.offset);if(hit==null&&key!=null)cache?.put(key,raw);onPhrase598?.call(part.score,raw);onSegment599?.call(part,raw);done+=part.score.notes.length;progress(done,total);
 }check();return wave;
}

List<Map<String,dynamic>> desktopOpenUtauMidiBatch808(List<VocalSegment586> parts,Map<String,dynamic> config)=>[
 for(final p in parts){'score':openUtauMidi587(p.score),'track':0,'channel':0,'config':config},
];
