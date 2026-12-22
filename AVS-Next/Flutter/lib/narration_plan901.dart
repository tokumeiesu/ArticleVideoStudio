import 'core.dart';
import 'speech_production.dart';

String? narrationInstruction901(String input){
 if(input.length>2000)return null;
 final match=RegExp(r'^(?:読み上げ|ナレーション)(?:を)?(?:追加|作成)(?:して)?[：:]\s*「([^「」\u0000]+)」[。.]?$').firstMatch(input.trim());
 final text=match?[1]?.trim();
 return text==null||text.isEmpty?null:text;
}

class NarrationDraft901{
 const NarrationDraft901(this.text,this.revision,this.tick,this.folder,this.projectEpoch);
 final String text;
 final int revision,tick;
 final String? folder;
 final Object? projectEpoch;
}

class NarrationVoice901{
 const NarrationVoice901(this.slot,this.voice);
 final int slot;
 final SpeechVoice voice;
 bool matches(List<SpeechVoice?> cast)=>slot>=0&&slot<cast.length&&
   cast[slot]?.key==voice.key&&cast[slot]?.name==voice.name&&cast[slot]?.native592==voice.native592;
}

int narrationStart901(int tick,Json? folder){
 if(tick<0)throw const FormatException('配置位置が範囲外です');
 if(folder!=null){
   final start=folder['start'],duration=folder['duration'];
   if(start is! int||duration is! int||duration<=0||tick<start||tick-start>=duration){
     throw StateError('再生ヘッドを配置先フォルダー内へ移動してください');
   }
 }
 return tick;
}
