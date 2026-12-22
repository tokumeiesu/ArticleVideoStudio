import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' show sha256;
import 'voice_score295.dart';
import 'environment_tasks.dart';

// Already rendered audio, not a substitute for model/runtime admission on misses.
// Keep only in RAM. Managed setup changes retire the entire cache namespace.
class SpeechNoteCache605 {
 SpeechNoteCache605({this.limit=24*1024*1024});
 final int limit;int _bytes=0;
 final _entries=LinkedHashMap<String,Uint8List>();
 int get bytes=>_bytes;
 String key(String identity,int style,VoiceScoreNote n)=>jsonEncode([identity,style,n.lyric,n.length,n.midi,n.intensity]);
 Uint8List? get(String key){final v=_entries.remove(key);if(v!=null)_entries[key]=v;return v;}
 void put(String key,VoiceScoreNote n,Uint8List wav){
  verifyVoiceScoreWave(singleSpeechNote605(n),wav);
  if(wav.length>limit)return;
  _bytes-=_entries.remove(key)?.length??0;
  _entries[key]=Uint8List.fromList(wav);_bytes+=wav.length;
  while(_bytes>limit){_bytes-=_entries.remove(_entries.keys.first)!.length;}
 }
 void clear(){_entries.clear();_bytes=0;}
}
final speechNoteCache605=SpeechNoteCache605();
int _epoch605=0;String? _lastSetup605;
void _setupChanged605(){final active=environmentTasks.active;if(active!=null&&active!=_lastSetup605){_epoch605++;speechNoteCache605.clear();}_lastSetup605=active;}
final bool _listener605=((){environmentTasks.addListener(_setupChanged605);return true;})();
// File identity stamps invalidate previously generated PCM when a managed model
// is replaced. Actual model hashes are still checked by the existing engines
// on inference. Unknown layouts disable cross-edit reuse rather than guessing.
Future<String?> speechIdentity605(String provider,List<Directory> roots,{List<File> receipts=const []})async{
 if(!_listener605||environmentTasks.active!=null)return null;
 final epoch=_epoch605,rows=<List<Object>>[];var models=0,visited=0;
 try{
  for(final item in receipts){final stat=await item.stat();if(stat.size<=0||stat.size>1024*1024)return null;rows.add([item.absolute.path,stat.size,stat.modified.microsecondsSinceEpoch,stat.changed.microsecondsSinceEpoch,(await sha256.bind(item.openRead()).first).toString()]);}
  for(final root in roots){if(!await root.exists())continue;
   await for(final item in root.list(recursive:true,followLinks:false)){
    if(++visited>60000)return null;
    if(item is! File)continue;final path=item.path.toLowerCase();
    final model=path.endsWith('.vvm')||path.endsWith('.aivm')||path.endsWith('.aivmx')||(provider=='AivisSpeech'&&(path.endsWith('.onnx')||path.endsWith('.safetensors')||path.endsWith('.pth')||path.endsWith('.pt')));
    final marker=path.endsWith('.avs-receipt.json')||path.endsWith('ready.txt')||path.endsWith('acoustic279.ready');
    if(!model&&!marker)continue;
    final stat=await item.stat();if(stat.size<=0)return null;
    if(model)models++;
    rows.add([item.absolute.path,stat.size,stat.modified.microsecondsSinceEpoch,stat.changed.microsecondsSinceEpoch,if(marker&&stat.size<=1024*1024)(await sha256.bind(item.openRead()).first).toString()]);
    if(rows.length>512)return null;
   }
  }
  if(models==0||epoch!=_epoch605||environmentTasks.active!=null)return null;
  rows.sort((a,b)=>(a.first as String).compareTo(b.first as String));
  return sha256.convert(utf8.encode(jsonEncode(['speech605-v1',provider,epoch,rows]))).toString();
 }catch(_){return null;}
}
VoiceScore singleSpeechNote605(VoiceScoreNote n)=>VoiceScore([VoiceScoreNote(0,n.length,n.midi,n.intensity,n.lyric)],n.length);
typedef SpeechBatchRenderer605=Future<Uint8List> Function(VoiceScore score,void Function(int,int) progress,void Function(VoiceScoreNote,Uint8List) onNote);
// Talk-model notes are independent. Compact only misses into one engine batch,
// keep all original sample positions, and publish each cached/finished note now.
Future<Uint8List> renderSpeechCached605(VoiceScore score,String? identity,int style,SpeechBatchRenderer605 render,void Function() check,void Function(int,int) progress,void Function(VoiceScoreNote,Uint8List) onNote,{SpeechNoteCache605? cache})async{
 score.validate();check();if(identity==null)return render(score,progress,onNote);
 final store=cache??speechNoteCache605,pcm=Uint8List(score.ticks*50),missing=<String,List<VoiceScoreNote>>{},done=<String>{};var count=0;
 void publish(String key,List<VoiceScoreNote> notes,Uint8List wav){
  if(done.contains(key))return;check();verifyVoiceScoreWave(singleSpeechNote605(notes.first),wav);
  for(final n in notes){pcm.setRange(n.start*50,(n.start+n.length)*50,wav,44);onNote(n,wav);progress(++count,score.notes.length);}
  done.add(key);
 }
 final groups=<String,List<VoiceScoreNote>>{};
 for(final n in score.notes){(groups[store.key(identity,style,n)]??=[]).add(n);}
 for(final e in groups.entries){check();final hit=store.get(e.key);if(hit!=null){publish(e.key,e.value,hit);}else{missing[e.key]=e.value;}}
 if(missing.isNotEmpty){
  var tick=0;final notes=<VoiceScoreNote>[],keys=<int,String>{};
  for(final e in missing.entries){final n=e.value.first;keys[tick]=e.key;notes.add(VoiceScoreNote(tick,n.length,n.midi,n.intensity,n.lyric));tick+=n.length;}
  final compact=VoiceScore(notes,tick);compact.validate();
  void completed(VoiceScoreNote n,Uint8List wav){check();final key=keys[n.start];if(key==null)throw const FormatException('歌唱キャッシュ音符位置');if(done.contains(key))return;store.put(key,n,wav);publish(key,missing[key]!,wav);}
  final rendered=await render(compact,(_,__){},completed);check();verifyVoiceScoreWave(compact,rendered);
  for(final n in notes){if(!done.contains(keys[n.start]))completed(n,voiceScoreWave(Uint8List.sublistView(rendered,44+n.start*50,44+(n.start+n.length)*50)));}
 }
 check();final wave=voiceScoreWave(pcm);verifyVoiceScoreWave(score,wave);return wave;
}
