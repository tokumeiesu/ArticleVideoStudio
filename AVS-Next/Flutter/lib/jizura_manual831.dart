import 'package:flutter/widgets.dart';
import 'core.dart';
import 'dart:math' as math;
import 'jizura_lyrics839.dart';

typedef JizuraCue831=({int start,int duration,String text});
const jizuraMaxRows831=200;
const _maxTick=3600000000;

List<JizuraCue831> validateJizura831(Iterable<JizuraCue831> source){
 final rows=source.toList(),result=<JizuraCue831>[];
 if(rows.length>jizuraMaxRows831)throw const FormatException('1回につき200行までです。');
 var prev=0;
 for(final row in rows){
  if(row.start<prev||row.duration<=0||row.start+row.duration>_maxTick||
      row.text.trim().isEmpty||row.text.length>4000||row.text.contains('\u0000')){
   throw const FormatException('時刻の順番、重なり、または字幕の長さを確認してください。');
  }
  result.add(row);prev=row.start+row.duration;
 }
 return List.unmodifiable(result);
}
List<JizuraCue831> importJizura831(String input,String extension,int rate){
 if(rate<=0||input.length>1024*1024)throw const FormatException('字幕ファイルの形式・サイズを確認してください。');
 final raw=input.replaceFirst('\ufeff','').replaceAll('\r\n','\n').replaceAll('\r','\n').trim();
 int stamp(Match m,int first){
  final h=m.group(first),min=int.parse(m.group(first+1)!),sec=int.parse(m.group(first+2)!);
  final fraction=m.group(first+3)??'0';
  if(sec>=60||(h!=null&&min>=60))throw const FormatException('不正なタイムコードです。');
  final ms=((h==null?0:int.parse(h))*3600+min*60+sec)*1000+int.parse(fraction.padRight(3,'0'));
  return (ms*rate/1000).round();
 }
 if(extension=='srt'){
  final timed=RegExp(r'^(\d{1,2}):(\d{2}):(\d{2})[,.](\d{3})\s+-->\s+(\d{1,2}):(\d{2}):(\d{2})[,.](\d{3})(?:\s+.*)?$');
  final rows=<JizuraCue831>[];
  for(final block in raw.split(RegExp(r'\n[ \t]*\n'))){
   final lines=block.split('\n');
   final at=lines.isNotEmpty&&RegExp(r'^\d+$').hasMatch(lines.first.trim())?1:0;
   if(lines.length<=at+1)throw const FormatException('SRTのタイムコード または字幕がありません。');
   final m=timed.firstMatch(lines[at].trim());if(m==null)throw const FormatException('SRTのタイムコードを確認してください。');
   final a=stamp(m,1),b=stamp(m,5);
   rows.add((start:a,duration:b-a,text:lines.skip(at+1).join('\n').trim()));
  }
  return validateJizura831(rows);
 }
 if(extension!='lrc')throw const FormatException('LRCまたはSRTを選択してください。');
 final mark=RegExp(r'\[(?:(\d{1,2}):)?(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
 final pairs=<(int,String)>[];
 var offset=0;
 for(final line in raw.split('\n')){
  final off=RegExp(r'^\[offset:([+-]?\d{1,8})\]$',caseSensitive:false).firstMatch(line.trim());
  if(off!=null){offset=(int.parse(off.group(1)!)*rate/1000).round();continue;}
  final matches=mark.allMatches(line).toList();if(matches.isEmpty)continue;
  final text=line.substring(matches.last.end).trim();if(text.isEmpty)continue;
  for(final m in matches){
   if(pairs.length>=jizuraMaxRows831)throw const FormatException('1回につき200行までです。');
   pairs.add((stamp(m,1),text));
  }
 }
 if(pairs.isEmpty)throw const FormatException('LRCの時刻付き行がありません。');
 pairs.sort((a,b)=>a.$1.compareTo(b.$1));
 return validateJizura831([for(var i=0;i<pairs.length;i++)
   (start:pairs[i].$1+offset,duration:i+1<pairs.length?pairs[i+1].$1-pairs[i].$1:rate*3,text:pairs[i].$2)]);
}

class JizuraManual831 extends ChangeNotifier{
 final input=TextEditingController();
 bool timed836=false;
 String language839='auto',detected839='';
 double offset839=.4,bpm839=0,lineScale839=1;
 bool snap839=true;
 JizuraDoc839 parsed839=parseJizura839('');
 List<({List<JizuraCue831> rows,int index,bool timed})> taps839=[];
 void languageChoice839(String v){language839=v;_edit++;notifyListeners();}
 void changeTiming839(int rate,{double? offset,double? bpm,double? lineScale,bool? snap,bool clear=false}){
  offset839=offset??offset839;bpm839=bpm??bpm839;
  lineScale839=lineScale??lineScale839;snap839=snap??snap839;
  if(clear){timed836=false;taps839.clear();}
  write(input.text,_anchor??0,rate);
 }
 void tapBack839(){
  if(taps839.isEmpty)return;final old=taps839.removeLast();
  _rows=old.rows;_tap=old.index;timed836=old.timed;_edit++;notifyListeners();
 }
 void tapFrom839(int i){_tap=i.clamp(0,_rows.length);notifyListeners();}
 Json timingConfig839()=>{'bpm':bpm839,'offset':offset839,'lineScale':lineScale839,'snap':snap839};

 List<JizuraCue831> _rows=const [];
 List<JizuraCue831> get rows=>_rows;
 int? _anchor;
 int get anchor839=>_anchor??0;
 set anchor839(int v)=>_anchor=v;
 int _tap=0,_edit=0;
 int get generation=>_edit;
 int get tapIndex=>_tap;
 bool _whisper=false,_valid=true;
 bool get valid=>_valid;
 void markInvalid(){if(_valid){_valid=false;notifyListeners();}}
 bool get whisper=>_whisper;
 void useWhisper(bool v){if(_whisper!=v){_whisper=v;notifyListeners();}}
 List<Json> get cues=>[for(final x in _rows){'start':x.start,'duration':x.duration,'text':x.text}];
 void write(String raw,int now,int rate){
  parsed839=parseJizura839(raw);
  final out=<JizuraCue831>[];
  final anchor=_anchor??now;
  final estimate=jizuraTiming839(parsed839.lines,offset:offset839,bpm:bpm839,scale:lineScale839);
  for(var i=0;i<parsed839.lines.length;i++){
   final l=parsed839.lines[i],old=timed836&&i<_rows.length?_rows[i]:null;
   final start=old?.start??(anchor+estimate[i].$1*rate).round();
   final end=old==null?anchor+(estimate[i].$2*rate).round():start+old.duration;
   final duration=i+1<estimate.length&&old==null?math.min(end-start,
      math.max(1,anchor+(estimate[i+1].$1*rate).round()-start)):end-start;
   out.add((start:start,duration:duration,text:l.instrumental?'［間奏］':l.text));
  }
  _rows=validateJizura831(out);_valid=true;_anchor=out.isEmpty?null:anchor;
  _tap=_tap.clamp(0,_rows.length).toInt();_edit++;notifyListeners();
 }
 void replace(Iterable<JizuraCue831> r){
  timed836=true;
  final rows=validateJizura831(r);
  _rows=rows;_valid=true;_anchor=rows.firstOrNull?.start;_tap=0;_edit++;
  input.text=rows.map((x)=>x.text.replaceAll('\n',' ')).join('\n');
  parsed839=parseJizura839(input.text);taps839.clear();
  _whisper=false;notifyListeners();
 }
 void reset(){replace(const []);timed836=false;offset839=.4;bpm839=0;lineScale839=1;snap839=true;language839="auto";detected839="";}
 void startTapping(){_tap=0;notifyListeners();}
 void tapAt(int tick){
  if(_tap>=_rows.length)return;
  final i=_tap,old=_rows[i],next=<JizuraCue831>[..._rows];
  if(tick<0||(i>0&&tick<=next[i-1].start))throw const FormatException('前の行より後で同期してください。');
  // Adjust the preceding cue's end; move only downstream auto estimates when
  // otherwise necessary. Imported or explicitly edited gaps can be set again.
  if(i>0){final p=next[i-1];next[i-1]=(start:p.start,duration:tick-p.start,text:p.text);}
  next[i]=(start:tick,duration:old.duration,text:old.text);
  for(var j=i+1;j<next.length;j++){
   final prev=next[j-1],row=next[j],end=prev.start+prev.duration;
   if(row.start<end)next[j]=(start:end,duration:row.duration,text:row.text);
  }
  final checked=validateJizura831(next);
  taps839.add((rows:_rows,index:_tap,timed:timed836));
  timed836=true;_rows=checked;_tap++;_edit++;notifyListeners();
 }
 void edit(int index,int start,int duration){
  if(index<0||index>=_rows.length)throw const FormatException('選択した字幕行がありません。');
  final copy=[..._rows];copy[index]=(start:start,duration:duration,text:_rows[index].text);
  timed836=true;_rows=validateJizura831(copy);_edit++;notifyListeners();
 }
 @override void dispose(){input.dispose();super.dispose();}
}
