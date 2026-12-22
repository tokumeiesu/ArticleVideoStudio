// Port of Foundation PythonVoiceR117/worker.py note_query / score_piece.
// VOICEVOX talk model with scored prosody, NOT a singing-trained model.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:convert';

const openUtauMinNoteTicks775=10;
const speechMinNoteTicks775=39;

class VoiceScoreNote {
 const VoiceScoreNote(this.start,this.length,this.midi,this.intensity,this.lyric,{this.expression600});
 final Map<String,dynamic>? expression600;
 final int start,length,midi,intensity;final String lyric;
}
class VoiceScore {
 const VoiceScore(this.notes,this.ticks);
 final List<VoiceScoreNote> notes;final int ticks;
 void validate({int minNoteTicks=speechMinNoteTicks775}){
  if(notes.isEmpty||notes.length>128||ticks<minNoteTicks||ticks>28800)throw const FormatException('歌唱譜面は最大30秒・128音符');
  var end=0;for(final n in notes){if(n.start<end||n.length<minNoteTicks||n.length>9600||n.start+n.length>ticks||n.midi<24||n.midi>96||n.intensity<1||n.intensity>100||n.lyric.isEmpty||n.lyric.trim()!=n.lyric||n.lyric.runes.length>32||n.lyric.toLowerCase()=='r'||n.lyric.runes.any((c)=>c<32||(c>=127&&c<=159)))throw const FormatException('単旋律・歌詞・音程・長さを確認してください');end=n.start+n.length;}
 }
 // Convert the selected source track/channel to the legacy fixed 120 BPM clock.
 factory VoiceScore.fromMidi(Map<String,dynamic> score,int track,int channel,{int minNoteTicks=speechMinNoteTicks775}){
  final ppq=score['ppq'] as int;if(ppq<1||ppq>32767)throw const FormatException('PPQ不正');
  final tempos=(score['tempos'] as List).cast<Map>();if(tempos.length>4096)throw const FormatException('テンポ数上限');
  var prior=-1;for(final t in tempos){final a=t['tick'] as int,u=t['us'] as int;if(a<0||a<prior||u<1||u>0xffffff)throw const FormatException('テンポ不正');prior=a;}
  int clock(int tick){if(tick<0||tick>100000000)throw const FormatException('tick範囲');var at=0,us=500000;double seconds=0;for(final t in tempos){final a=t['tick'] as int;if(a>tick)break;seconds+=(a-at)*us/1000000/ppq;at=a;us=t['us'] as int;}seconds+=(tick-at)*us/1000000/ppq;if(seconds>30)throw const FormatException('歌唱は30秒以内');return (seconds*960).round();}
  final rows=(score['notes'] as List).cast<Map>().where((n)=>n['track']==track&&n['channel']==channel).toList()..sort((a,b)=>(a['start'] as int).compareTo(b['start'] as int));
  if(rows.isEmpty||rows.length>128)throw const FormatException('歌唱譜面は1〜128音符');
  final notes=<VoiceScoreNote>[];var end=0,sourceEnd=0;
  for(final r in rows){final start=r['start'] as int,length=r['length'] as int,v=r['velocity'] as int;if(start<sourceEnd||length<1||v<1||v>127)throw const FormatException('単旋律・音符範囲');final a=clock(start),b=clock(start+length);notes.add(VoiceScoreNote(a,b-a,r['pitch'] as int,(v*100/127).round().clamp(1,100).toInt(),r['lyric'] as String));end=b;sourceEnd=start+length;}
  final result=VoiceScore(notes,end);result.validate(minNoteTicks:minNoteTicks);return result;
 }
}
void tuneVoiceScoreQuery(Map data,VoiceScoreNote note){
 final phrases=data['accent_phrases'];if(phrases is! List||phrases.isEmpty||phrases.length>64)throw const FormatException('韻律不正');
 final moras=<Map>[];for(final p in phrases){if(p is! Map||p['moras'] is! List)throw const FormatException('音素不正');for(final m in p['moras'] as List){if(m is! Map)throw const FormatException('音素不正');moras.add(m);}final pause=p['pause_mora'];if(pause!=null){if(pause is! Map)throw const FormatException('休止不正');moras.add(pause);} }
 if(moras.isEmpty||moras.length>512)throw const FormatException('音素数上限');
 double value(dynamic x){if(x is! num||!x.isFinite||x<0)throw const FormatException('音素値不正');return x.toDouble();}
 double total=0;var voiced=false;for(final m in moras){total+=value(m['consonant_length']??0)+value(m['vowel_length']);voiced|=value(m['pitch'])>0;}
 if(!total.isFinite||total<=0||!voiced)throw const FormatException('有声音のない歌詞');
 final scale=note.length/960/total,pitch=math.log(440*math.pow(2,(note.midi-69)/12));
 for(final m in moras){if(m['consonant_length']!=null)m['consonant_length']=value(m['consonant_length'])*scale;m['vowel_length']=value(m['vowel_length'])*scale;if(value(m['pitch'])>0)m['pitch']=pitch;}
 data.addAll(<String,dynamic>{'speedScale':1.0,'pitchScale':0.0,'intonationScale':1.0,'volumeScale':note.intensity/100,'prePhonemeLength':0.0,'postPhonemeLength':0.0,'outputSamplingRate':24000,'outputStereo':false});
}
// Validate native PCM, then preserve the legacy exact-duration and edge fades.
Uint8List fitVoiceScoreNote(Uint8List wav,int frames){
 if(frames<1||frames>240000||wav.length<44)throw const FormatException('PCM範囲');final b=ByteData.sublistView(wav);
 String tag(int i)=>ascii.decode(wav.sublist(i,i+4),allowInvalid:true);
 if(tag(0)!='RIFF'||tag(8)!='WAVE'||b.getUint32(4,Endian.little)+8!=wav.length)throw const FormatException('RIFF不正');
 int? offset,size;var fmt=false,i=12;while(i+8<=wav.length){final n=b.getUint32(i+4,Endian.little),at=i+8;if(n>wav.length-at)throw const FormatException('WAVチャンク不正');if(tag(i)=='fmt '){if(fmt||n<16||b.getUint16(at,Endian.little)!=1||b.getUint16(at+2,Endian.little)!=1||b.getUint32(at+4,Endian.little)!=24000||b.getUint32(at+8,Endian.little)!=48000||b.getUint16(at+12,Endian.little)!=2||b.getUint16(at+14,Endian.little)!=16)throw const FormatException('24kHz mono PCM16が必要');fmt=true;}if(tag(i)=='data'){if(offset!=null||n==0||n.isOdd)throw const FormatException('PCMデータ不正');offset=at;size=n;}i=at+n+(n.isOdd?1:0);}
 if(i!=wav.length||!fmt||offset==null||size==null)throw const FormatException('WAV不完全');final count=size~/2;if((count-frames).abs()>math.max(2400,frames~/8))throw const FormatException('音符長の誤差が大きすぎます');
 final out=ByteData(frames*2),used=math.min(count,frames),ramp=math.min(120,used~/2);var signal=false;
 for(var j=0;j<used;j++){final gain=ramp==0?1.0:math.min(1.0,math.min((j+1)/ramp,(used-j)/ramp));final x=(b.getInt16(offset+j*2,Endian.little)*gain).round();out.setInt16(j*2,x,Endian.little);signal|=x!=0;}
 if(!signal)throw const FormatException('無音の歌唱音符');return out.buffer.asUint8List();
}
Uint8List _voiceScoreHeader598(int length){
 if(length<1||length.isOdd||length>1440000)throw const FormatException('歌唱PCM容量不正');final out=Uint8List(44),b=ByteData.sublistView(out);void str(int at,String s)=>out.setRange(at,at+s.length,ascii.encode(s));
 str(0,'RIFF');b.setUint32(4,36+length,Endian.little);str(8,'WAVE');str(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,1,Endian.little);b.setUint32(24,24000,Endian.little);b.setUint32(28,48000,Endian.little);b.setUint16(32,2,Endian.little);b.setUint16(34,16,Endian.little);str(36,'data');b.setUint32(40,length,Endian.little);return out;
}
Uint8List voiceScoreWave(Uint8List pcm){final header=_voiceScoreHeader598(pcm.length),out=Uint8List(44+pcm.length);out.setRange(0,44,header);out.setRange(44,out.length,pcm);return out;}
// Both paths emit canonical PCM16. Do not publish silent notes, incorrect
// durations or audible rests, even if a backend reports success.
void verifyVoiceScoreWave(VoiceScore score,Uint8List wave){
 score.validate();if(wave.length!=44+score.ticks*50)throw const FormatException('歌唱PCM長不一致');
 final pcm=Uint8List.sublistView(wave,44),expected=_voiceScoreHeader598(pcm.length);
 for(var i=0;i<44;i++){if(wave[i]!=expected[i])throw const FormatException('歌唱WAVヘッダー不一致');}
 final b=ByteData.sublistView(pcm);var at=0;
 void silence(int until){for(;at<until;at++){if(b.getInt16(at*2,Endian.little)!=0)throw const FormatException('休符に信号があります');}}
 for(final n in score.notes){silence(n.start*25);var signal=false;for(;at<(n.start+n.length)*25;at++){signal|=b.getInt16(at*2,Endian.little)!=0;}if(!signal)throw const FormatException('無音の歌唱音符');}
 silence(score.ticks*25);
}

// The Foundation progressive score producer publishes completed notes only.
// Here the whole score is still committed atomically, but a job-local cache
// avoids re-rendering identical notes. No audio survives the render or crosses
// a voice/model selection. The unique PCM total cannot exceed score duration.
Future<Uint8List> renderVoiceScorePieces(VoiceScore score,
    Future<Uint8List> Function(VoiceScoreNote) renderNote,
    void Function() check,void Function(int,int) progress,{void Function(VoiceScoreNote,Uint8List)? onNote604}) async {
 score.validate();check();final pcm=Uint8List(score.ticks*50);
 final cache=<(String,int,int,int),Uint8List>{};var done=0;
 try{
  for(final n in score.notes){
   check();final key=(n.lyric,n.midi,n.length,n.intensity);
   var piece=cache[key];
   if(piece==null){
    final wav=await renderNote(n);check();
    verifyVoiceScoreWave(VoiceScore([VoiceScoreNote(0,n.length,n.midi,n.intensity,n.lyric)],n.length),wav);
    piece=Uint8List.fromList(Uint8List.sublistView(wav,44));cache[key]=piece;
   }
   check();pcm.setRange(n.start*50,(n.start+n.length)*50,piece);onNote604?.call(n,voiceScoreWave(piece));progress(++done,score.notes.length);
  }
  check();final out=voiceScoreWave(pcm);verifyVoiceScoreWave(score,out);return out;
 }finally{cache.clear();}
}

// Bounded raw-source LRU for AIVMX score jobs. The caller fixes the speaker
// for its entire lifetime. Retain source only after successful DSP validation.
class VoiceScoreSourceCache {
 VoiceScoreSourceCache({this.limit=4*1024*1024});
 final int limit;final _rows=<String,Uint8List>{};int _bytes=0;
 int get bytes=>_bytes;
 Uint8List? get(String lyric){final data=_rows.remove(lyric);if(data!=null)_rows[lyric]=data;return data;}
 void put(String lyric,Uint8List data){
  if(data.isEmpty||data.length>limit)return;
  final old=_rows.remove(lyric);if(old!=null)_bytes-=old.length;
  while(_rows.isNotEmpty&&(_bytes+data.length>limit||_rows.length>=128)){
   _bytes-=_rows.remove(_rows.keys.first)!.length;
  }
  _rows[lyric]=data;_bytes+=data.length;
 }
 void clear(){_rows.clear();_bytes=0;}
}
