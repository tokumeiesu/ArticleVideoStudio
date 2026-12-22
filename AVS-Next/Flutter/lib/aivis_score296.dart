import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'bundled_aivis_frontend.dart';
import 'environment_aivis_execution.dart';
import 'embedded_ai_runtime.dart';
import 'speech_production.dart' show SpeechVoice,parseSpeechVoices;
import 'voice_score295.dart';
import 'inference_memory.dart';
import 'platform/native_library.dart' show applicationDataRoot;

// One desktop engine for the entire score; mobile uses the existing internal
// BERT then bounded acoustic batches. DSP is trusted bundled code on both paths.
class AivisScoreClient {
 final _desktop=InstalledAivis();
 final _mobile=BundledAivisClient();
 final bool mobile=bundledAivisAcousticAvailable;
 bool _cancelled=false;
 void check(){if(_cancelled)throw StateError('Aivis歌唱を中断しました');}
 void cancel(){_cancelled=true;_desktop.cancel();_mobile.cancel();}
 Future<void> close()async{cancel();await _desktop.close();}
 Future<List<SpeechVoice>> voices()async{
  check();final data=await (mobile?_mobile.execute('voices'):_desktop.execute('voices'));check();
  return parseSpeechVoices('AivisSpeech',jsonDecode(utf8.decode(data)));
 }
 Future<Uint8List> _note(VoiceScoreNote note,int style,VoiceScoreSourceCache sources,Map<String,Uint8List> prepared)async{
  check();if(!mobile)return _desktop.execute('score_note',style:style,text:note.lyric,note:note);
  final raw=sources.get(note.lyric)??prepared.remove(note.lyric)??await _mobile.execute('synthesize',style:style,text:note.lyric);check();
  if(raw.length>4*1024*1024)throw const FormatException('AIVMX音符PCM容量上限');
  final root=Directory('${(await applicationDataRoot()).path}/daw/jobs');await root.create(recursive:true);
  final dir=await root.createTemp('avs-aivis-note-');
  try{
   await File('${dir.path}/source.wav').writeAsBytes(raw,flush:true);check();
   final result=await inferenceMemory.run(const MemoryNeed('Aivis歌唱DSP',128*memoryMiB),()=>runBundledAivisScore({'op':'aivis_score_note','directory':dir.absolute.path,'midi':note.midi,'intensity':note.intensity,'frames':note.length*25}),check:check);check();
   final file=File('${dir.path}/note.wav');if(result['frames']!=note.length*25||await file.length()!=44+note.length*50)throw StateError('AIVMX音符長不一致');
   final wav=await file.readAsBytes();check();
   verifyVoiceScoreWave(VoiceScore([VoiceScoreNote(0,note.length,note.midi,note.intensity,note.lyric)],note.length),wav);
   sources.put(note.lyric,raw);return wav;
  }finally{await dir.delete(recursive:true);}
 }
 Future<Uint8List> render(VoiceScore score,int style,void Function(int,int) progress,{void Function(VoiceScoreNote,Uint8List)? onNote604})async{
  score.validate();check();
  if(!mobile){var done=0;final wav=await _desktop.execute('score_batch604',style:style,score604:score,onNote604:(n,bytes){check();onNote604?.call(n,bytes);progress(++done,score.notes.length);});check();verifyVoiceScoreWave(score,wav);return wav;}
  final sources=VoiceScoreSourceCache(),prepared=<String,Uint8List>{};
  try{return await renderVoiceScorePieces(score,(n)async{
   if(mobile&&sources.get(n.lyric)==null&&!prepared.containsKey(n.lyric)){
    // First note immediately; subsequent groups prefetch at most four unique lyrics.
    final at=score.notes.indexOf(n),end=(at+(at==0?1:4)).clamp(0,score.notes.length).toInt();
    prepared.clear();final lyrics=<String>{n.lyric};for(final next in score.notes.sublist(at,end)){if(sources.get(next.lyric)==null&&!prepared.containsKey(next.lyric))lyrics.add(next.lyric);}
    final list=lyrics.toList(),waves=await _mobile.scoreSources(style,list);check();
    for(var i=0;i<list.length;i++){if(waves[i].length>4*1024*1024)throw const FormatException('AIVMX音符PCM容量上限');prepared[list[i]]=waves[i];}
   }
   return _note(n,style,sources,prepared);
  },check,progress,onNote604:onNote604);}
  finally{sources.clear();prepared.clear();}
 }
}
