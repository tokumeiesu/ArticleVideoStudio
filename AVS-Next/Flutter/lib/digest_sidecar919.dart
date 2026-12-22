import 'dart:convert';
import 'dart:io';

import 'digest_caption_publish912.dart';
import 'digest_export_range917.dart';

class DigestSidecarCue919 {
  const DigestSidecarCue919(this.start,this.end,this.text);
  final int start,end;
  final String text;
}
class DigestSidecarChapter919 {
  const DigestSidecarChapter919(this.tick,this.title);
  final int tick;
  final String title;
}
class DigestSidecarPlan919 {
  const DigestSidecarPlan919(this.range,this.cues,this.chapters);
  final DigestExportRange917 range;
  final List<DigestSidecarCue919> cues;
  final List<DigestSidecarChapter919> chapters;
}

DigestSidecarPlan919 parseDigestSidecars919(Map<String,dynamic> raw,Map<String,dynamic> expected){
  const invalid=FormatException('字幕またはチャプターの時刻・内容を確認できません。');
  final plan=raw['plan'],c=raw['cues'],h=raw['chapters'];
  if(raw.length!=3||plan is! Map<String,dynamic>||!sameDigestReceipt912(plan,expected)||
     c is! List||c.length>3||h is! List||h.isEmpty||h.length>4)throw invalid;
  final range=DigestExportRange917.parse(plan);
  final ids=plan['members'];
  if(ids is! List||ids.isEmpty||ids.length>3||
     h.length!=ids.length+(plan['intro']!=null?1:0))throw invalid;
  final cues=<DigestSidecarCue919>[],chapters=<DigestSidecarChapter919>[];
  var previous=range.start-1;
  for(final row in c){
    if(row is! Map||row.length!=3)throw invalid;
    final start=row['start'],end=row['end'],text=row['text'];
    if(start is! int||end is! int||start<range.start||start<previous||end<=start||end>range.end||
       text is! String||text.trim().isEmpty||utf8.encode(text).length>16000||
       text.runes.any((v)=>(v<32&&v!=9&&v!=10&&v!=13)||(v>=127&&v<=159)))throw invalid;
    final tidy=text.replaceAll('\r\n','\n').replaceAll('\r','\n').split('\n')
      .where((line)=>line.trim().isNotEmpty).join('\n').trim();
    cues.add(DigestSidecarCue919(start,end,tidy));
    previous=start;
  }
  previous=range.start-1;
  for(final row in h){
    if(row is! Map||row.length!=2)throw invalid;
    final tick=row['tick'],title=row['title'];
    if(tick is! int||tick<range.start||tick<=previous||tick>=range.end||
       title is! String||title.trim().isEmpty||title.runes.length>120||utf8.encode(title).length>512||
       title.runes.any((v)=>v<32||(v>=127&&v<=159)))throw invalid;
    chapters.add(DigestSidecarChapter919(tick,title.trim()));
    previous=tick;
  }
  if(chapters.first.tick!=range.start)throw invalid;
  return DigestSidecarPlan919(range,List.unmodifiable(cues),List.unmodifiable(chapters));
}

int _digestMillis919(int tick,int origin,int rate){
  if(tick<origin||rate<1||rate>1000000)throw const FormatException('字幕を書き出す時間基準が不正です。');
  return (tick-origin)*1000~/rate;
}
String formatDigestOffset919(int tick,int origin,int rate,{bool srt=false}){
  final ms=_digestMillis919(tick,origin,rate),s=ms~/1000;
  String z(int value,int width)=>value.toString().padLeft(width,'0');
  return '${z(s~/3600,2)}:${z(s~/60%60,2)}:${z(s%60,2)}${srt?',':'.'}${z(ms%1000,3)}';
}
Map<String,String> encodeDigestSidecars919(DigestSidecarPlan919 plan,int rate,
    {required bool subtitles,required bool chapters,required String mediaStem}){
  if(!const ['movie','digest'].contains(mediaStem))throw const FormatException('字幕の出力名が不正です。');
  final origin=plan.range.start,out=<String,String>{};
  if(subtitles){
    if(plan.cues.isEmpty)throw StateError('書き出せる同期字幕がありません。');
    final blocks=<String>[];
    for(var i=0;i<plan.cues.length;i++){
      final c=plan.cues[i];
      if(_digestMillis919(c.end,origin,rate)<=_digestMillis919(c.start,origin,rate)){
        throw StateError('1ミリ秒未満の字幕区間を書き出せません。字幕の長さを調整してください。');
      }
      final a=formatDigestOffset919(c.start,origin,rate,srt:true),b=formatDigestOffset919(c.end,origin,rate,srt:true);
      blocks.add('${i+1}\n$a --> $b\n${c.text}');
    }
    out['$mediaStem.srt']='${blocks.join('\n\n')}\n';
  }
  if(chapters){
    if(plan.chapters.isEmpty)throw StateError('書き出せるチャプターがありません。');
    out['chapters.txt']='${plan.chapters.map((c)=>'${formatDigestOffset919(c.tick,origin,rate)}\t${c.title}').join('\n')}\n';
  }
  return Map.unmodifiable(out);
}

typedef RenderDigestBundle919=Future<Map<String,dynamic>> Function(String path);

/// All writers target a private job directory. The finished media and requested
/// UTF-8 sidecars are renamed together into the previously reserved output.
Future<Map<String,dynamic>> publishDigestSidecarBundle919(Directory root,Directory job,String format,
    DigestSidecarPlan919 plan,int rate,{required bool subtitles,required bool chapters,
    required void Function() check,required RenderDigestBundle919 render})async{
  if(!const ['avi','png','hevc','h264'].contains(format)||(!subtitles&&!chapters)){
    throw const FormatException('同梱する書き出し形式が不正です。');
  }
  final isMp4=format=='hevc'||format=='h264',isAvi=format=='avi';
  final encoded=encodeDigestSidecars919(plan,rate,subtitles:subtitles,chapters:chapters,
    mediaStem:isAvi?'movie':'digest');
  final finalDir=Directory('${root.path}/Bundle');
  Future<void> checkNoOutput()async{
    if(await FileSystemEntity.type(finalDir.path,followLinks:false)!=FileSystemEntityType.notFound){
      throw StateError('既存の書き出しフォルダーは上書きできません。');
    }
  }
  check();
  await checkNoOutput();
  final stage=await job.createTemp('bundle919-');
  try{
    final candidate=Directory('${stage.path}/payload');
    if(isMp4)await candidate.create();
    final renderPath=isMp4?'${candidate.path}/digest.mp4':candidate.path;
    check();
    final output=await render(renderPath);
    check();
    final mediaName=isMp4?'digest.mp4':isAvi?'movie.avi':'frame-000000.png';
    final media=File('${candidate.path}/$mediaName');
    if(!await media.exists()||await media.length()<16)throw StateError('映像を確認できず、まとめて取り消しました。');
    for(final entry in encoded.entries){
      check();
      final file=File('${candidate.path}/${entry.key}');
      await file.create(exclusive:true);
      await file.writeAsBytes(utf8.encode(entry.value),flush:true);
    }
    await checkNoOutput();
    check();
    await candidate.rename(finalDir.path);
    final names=[mediaName,...encoded.keys];
    return {...output,'message':'書き出しました: ${finalDir.path}\n${names.join(' / ')}'};
  }finally{
    if(await stage.exists())await stage.delete(recursive:true);
  }
}
