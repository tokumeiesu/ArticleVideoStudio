import 'dart:convert';

/// One 4/4 phrase, 16 steps per bar, 120 PPQ ticks per step.
/// No model-produced file paths, commands, or executable code are accepted.
class GeneratedMusic463 {
  const GeneratedMusic463(this.promptId,this.prompt,this.bpm,this.bars,this.program,this.notes,{this.parts464=const []});
  final String promptId,prompt;
  final int bpm,bars,program;
  final List<List<int>> notes;
  final List<MusicPart464> parts464;
  int get noteCount=>parts464.isEmpty?notes.length:parts464.fold<int>(0,(n,p)=>n+p.notes.length);
  double get seconds=>bars*240/bpm;
}
List<List<int>> parseMusic463(String raw,int bars,{int maxNotes=32}){
  if(raw.length>8192||![1,2,4].contains(bars)||maxNotes<1||maxNotes>32)throw const FormatException('楽譜の範囲不正');
  final data=jsonDecode(raw);
  if(data is! Map<String,dynamic>||data.length!=1||data['notes'] is! List)throw const FormatException('notesのみのJSONを返してください');
  final rows=data['notes'] as List;
  if(rows.isEmpty||rows.length>maxNotes)throw const FormatException('音符数が範囲外です');
  final result=<List<int>>[];
  for(final row in rows){
    if(row is! List||row.length!=4||row.any((v)=>v is! int))throw const FormatException('音符は4整数の配列です');
    final n=row.cast<int>(),start=n[0],length=n[1],pitch=n[2],velocity=n[3];
    if(start<0||start>=bars*16||length<1||length>bars*16-start||pitch<24||pitch>96||velocity<1||velocity>127)throw const FormatException('音符の時刻・音程・音量が範囲外です');
    result.add(List<int>.unmodifiable(n));
  }
  result.sort((a,b)=>a[0].compareTo(b[0])!=0?a[0].compareTo(b[0]):a[2].compareTo(b[2]));
  final ends=<int,int>{};
  for(final n in result){if((ends[n[2]]??0)>n[0])throw const FormatException('同じ音程の音符が重複しています');ends[n[2]]=n[0]+n[1];}
  return List<List<int>>.unmodifiable(result);
}

/// Roles and channels are assigned by AVS, never by model output.
class MusicPart464 {
  const MusicPart464(this.role,this.notes);
  final String role;
  final List<List<int>> notes;
}
List<MusicPart464> parseArrangement464(String raw,int bars,int count,{required int maxPerPart}) {
  if(raw.length>8192||![1,2,4].contains(bars)||![2,3].contains(count)||maxPerPart<1||maxPerPart>16)throw const FormatException('編曲の範囲不正');
  final data=jsonDecode(raw);
  if(data is! Map<String,dynamic>||data.length!=1||data['parts'] is! List)throw const FormatException('partsのみのJSONを返してください');
  final parts=data['parts'] as List;
  if(parts.length!=count)throw const FormatException('編曲パート数が一致しません');
  final result=<MusicPart464>[];
  for(var i=0;i<count;i++){
    final notes=parseMusic463(jsonEncode({'notes':parts[i]}),bars,maxNotes:maxPerPart);
    if(i==1&&notes.any((n)=>n[2]>60))throw const FormatException('ベースは24〜60の音程を使用してください');
    if(i==2&&notes.any((n)=>n[2]<35||n[2]>81))throw const FormatException('ドラムはGM音程35〜81を使用してください');
    result.add(MusicPart464(['主旋律','ベース','ドラム'][i],notes));
  }
  return List<MusicPart464>.unmodifiable(result);
}
