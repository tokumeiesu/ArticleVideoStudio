import 'avs_language822.dart';
import 'caption_appearance945.dart';

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'dock_services.dart';
import 'caption_flow900.dart';
import 'subtitles436.dart';
import 'platform/native_library.dart' as platform;

typedef CaptionCue942=({int start,int end,String text});
int parseCaptionTime942(String s){
  final m=RegExp(r'^(?:(\d{1,3}):)?([0-5]\d):([0-5]\d)[,.](\d{3})$').firstMatch(s);
  if(m==null)throw FormatException('字幕の時刻が不正です: $s');
  return (((int.parse(m[1]??'0')*60+int.parse(m[2]!))*60+int.parse(m[3]!))*1000)+int.parse(m[4]!);
}

List<CaptionCue942> parseCaptions942(String source,{required bool vtt}){
  var s=source.replaceAll('\r\n','\n').replaceAll('\r','\n').replaceFirst('\uFEFF','').trim();
  if(vtt){
    if(!RegExp(r'^WEBVTT[ \t]*\n').hasMatch(s))throw const FormatException('WEBVTT ヘッダーがありません');
    s=s.substring(s.indexOf('\n')+1).trim();
  }
  final rows=<CaptionCue942>[];
  for(final chunk in s.split(RegExp(r'\n[ \t]*\n'))){
    final lines=chunk.split('\n'),timeLine=lines.indexWhere((x)=>x.contains('-->'));
    if(timeLine<0||timeLine>1)throw const FormatException('未対応の字幕ブロックがあります');
    if(vtt&&timeLine==1)throw const FormatException('キューID付きWebVTTはまだ取り込めません');
    if(!vtt&&timeLine==1&&int.tryParse(lines.first.trim())==null)throw const FormatException('SRTの番号が不正です');
    final times=lines[timeLine].split('-->');
    if(times.length!=2)throw const FormatException('字幕時刻の区切りが不正です');
    final start=parseCaptionTime942(times[0].trim()),end=parseCaptionTime942(times[1].trim());
    final text=lines.skip(timeLine+1).join('\n').trim();
    if(text.isEmpty||text.length>4000||text.contains('\u0000')||RegExp(r'<[^>]+>').hasMatch(captionPlain945(text)))throw const FormatException('空のキュー、マークアップ、長すぎる字幕は取り込めません');
    if(end<=start||(rows.isNotEmpty&&rows.last.end>start))throw const FormatException('範囲が不正、または字幕が重複しています');
    rows.add((start:start,end:end,text:text));
    if(rows.length>400)throw const FormatException('1回の読み込みは400字幕までです');
  }
  return rows;
}

String captionTime942(int ms,{bool vtt=false}){
  String n(int v,int digits)=>v.toString().padLeft(digits,'0');
  return '${n(ms~/3600000,2)}:${n(ms~/60000%60,2)}:${n(ms~/1000%60,2)}${vtt?'.':','}${n(ms%1000,3)}';
}
String subtitleFile942(List<CaptionCue942> cues,{required bool vtt}){
  final buf=StringBuffer(vtt?'WEBVTT\n\n':'');
  for(final (i,c) in cues.indexed){
    if(!vtt)buf.writeln(i+1);
    buf.writeln('${captionTime942(c.start,vtt:vtt)} --> ${captionTime942(c.end,vtt:vtt)}');
    buf.writeln(c.text);buf.writeln();
  }
  return buf.toString();
}
List<({String id,int start,int duration,String text,Object? style,String? lane})> rootCaptions942(DockServices s){
  final records={for(final a in s.items('assets'))a['id'] as String:a['legacy']};
  final rows=<({String id,int start,int duration,String text,Object? style,String? lane})>[];
  for(final n in s.items('nodes')){
    if(n['parent']!=null)continue;
    final l=records[n['asset']], meta=l is Map?l['subtitle436']:null;
    if(meta is! Map||meta['text'] is! String||n['id'] is! String||n['start'] is! int||n['duration'] is! int)continue;
    rows.add((id:n['id'] as String,start:n['start'] as int,duration:n['duration'] as int,text:meta['text'] as String,style:meta['style900'],lane:n['lane'] as String?));
  }
  rows.sort((a,b)=>a.start.compareTo(b.start));return rows;
}

/// A non-destructive sidecar plan. The common timeline may layer captions;
/// emit one cue per change in the visible text, never an overlapping cue.
List<CaptionCue942> captionSidecar943(Map<String,dynamic> project,int start,int end,int rate){
  if(rate<=0||start<0||end<=start)return const [];
  final assets={for(final a in (project['assets'] as List? ?? const []).whereType<Map>())a['id']:a['legacy']};
  final lanes={for(final l in (project['lanes'] as List? ?? const []).whereType<Map>())l['id']:l};
  final solo=lanes.values.any((l)=>l['solo']==true);
  final events=<(int,int,String)>[];
  for(final n in (project['nodes'] as List? ?? const []).whereType<Map>()){
    final lane=lanes[n['lane']],asset=assets[n['asset']];
    final caption=asset is Map?asset['subtitle436']:null;
    final a=n['start'],d=n['duration'],text=caption is Map?caption['text']:null;
    if(n['parent']!=null||n['visible']==false||lane==null||lane['muted']==true||(solo&&lane['solo']!=true)||
      a is! int||d is! int||d<=0||text is! String||text.trim().isEmpty)continue;
    final left=a.clamp(start,end).toInt(),right=(a+d).clamp(start,end).toInt();
    final from=((left-start)*1000/rate).round(),to=((right-start)*1000/rate).round();
    if(to<=from)continue;
    final flat=captionPlain945(text).trim();if(flat.isEmpty)continue;
    events.add((from,1,flat));events.add((to,-1,flat));
    if(events.length>12000)throw StateError('字幕サイドカーの上限は6000クリップです');
  }
  events.sort((a,b)=>a.$1.compareTo(b.$1));
  final active=<String,int>{};final rows=<CaptionCue942>[];
  var cursor=0,index=0;
  while(index<events.length){
    final next=events[index].$1;
    if(next>cursor&&active.isNotEmpty){
      final text=active.keys.join('\n');
      if(rows.isNotEmpty&&rows.last.end==cursor&&rows.last.text==text){
        rows[rows.length-1]=(start:rows.last.start,end:next,text:text);
      }else{rows.add((start:cursor,end:next,text:text));}
    }
    do {
      final e=events[index++];final count=(active[e.$3]??0)+e.$2;
      if(count<=0){active.remove(e.$3);}else{active[e.$3]=count;}
    }while(index<events.length&&events[index].$1==next);
    cursor=next;
  }
  return rows;
}

Map<String,dynamic> withoutRootCaptionClips943(Map<String,dynamic> project){
  final captionAssets={for(final a in (project['assets'] as List? ?? const []).whereType<Map>())
    if(a['legacy'] is Map&&(a['legacy'] as Map)['subtitle436'] is Map)a['id']};
  return {...project,'nodes':[for(final n in (project['nodes'] as List? ?? const []).whereType<Map>())if(n['parent']!=null||!captionAssets.contains(n['asset']))n]};
}
Future<void> importCaptions942(BuildContext context,CaptionDraft900 draft)async{
  final before=DockServices.of(context);final selectedStyle=draft.style;
  final revision=before.snapshot['revision'],epoch=before.raster?.controls.projectEpoch,rate=(before.project['tick_rate'] as int?)??1000;
  void check(){
    if(!context.mounted)throw StateError('ドックを閉じたため中止しました');
    final now=DockServices.of(context);
    if(!now.writable||now.playing||now.snapshot['revision']!=revision||now.raster?.controls.projectEpoch!=epoch)throw StateError('字幕を配置するプロジェクトが変更されました');
  }
  final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'SRT / WebVTT',extensions:['srt','vtt'],uniformTypeIdentifiers:['public.text'])]);
  if(file==null)return;
  if(await file.length()>2*1024*1024)throw const FormatException('字幕ファイルの上限は2MiBです');
  final rows=parseCaptions942(await file.readAsString(),vtt:file.name.toLowerCase().endsWith('.vtt'));check();
  final root=Directory('${(await platform.applicationDataRoot()).path}/assets');await root.create(recursive:true);
  final dir=await root.createTemp('caption-import-');var committed=false;
  try{
    final cues=<Map<String,dynamic>>[];
    for(final (i,c) in rows.indexed){
      check();final path='${dir.path}/caption-$i.png';
      await renderSubtitle437(c.text,path,style827:selectedStyle);
      final from=(c.start*rate/1000).round(),to=(c.end*rate/1000).round();
      if(to<=from)throw const FormatException('プロジェクトの時間精度より短い字幕があります');
      cues.add({'start':from,'duration':to-from,'text':c.text,'path':path});
    }
    check();DockServices.of(context).execute({'op':'import_captions942','cues':cues,'style':selectedStyle.name,'expected_revision':revision});
    committed=true;
  }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}
Future<void> exportCaptions942(BuildContext context,{required bool vtt})async{
  final s=DockServices.of(context),rate=(s.project['tick_rate'] as int?)??1000;
  final data=captionSidecar943(s.project,0,rootCaptions942(s).fold(0,(end,c)=>c.start+c.duration>end?c.start+c.duration:end),rate);
  if(data.isEmpty)throw StateError('書き出し対象の表示中字幕がありません');
  final ext=vtt?'vtt':'srt';
  final f=await getSaveLocation(suggestedName:'captions.$ext',acceptedTypeGroups:[XTypeGroup(label:ext.toUpperCase(),extensions:[ext])]);
  if(f==null)return;
  if(!f.path.toLowerCase().endsWith('.$ext'))throw FormatException('保存名は .$ext で終えてください');
  await File(f.path).writeAsString(subtitleFile942(data,vtt:vtt),flush:true);
}

Future<void> retimeCaption942(BuildContext context,String id,int start,int duration)async{
  final s=DockServices.of(context),rev=s.snapshot['revision'],rate=(s.project['tick_rate'] as int?)??1000;
  String a=captionTime942((start*1000/rate).round(),vtt:true),b=captionTime942(((start+duration)*1000/rate).round(),vtt:true);
  final result=await showDialog<(int,int)>(context:context,builder:(cx)=>StatefulBuilder(builder:(ctx,update){
    (int,int)? range;
    try{final from=(parseCaptionTime942(a)*rate/1000).round(),to=(parseCaptionTime942(b)*rate/1000).round();if(to>from)range=(from,to-from);}catch(_){}
    return AlertDialog(title: Text(avsMessage822(context,'gui.3933b1467c786fba')),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(initialValue:a,onChanged:(v)=>update(()=>a=v),decoration: InputDecoration(labelText:avsMessage822(context,'gui.bcdaca915c752780'))),
        TextFormField(initialValue:b,onChanged:(v)=>update(()=>b=v),decoration: InputDecoration(labelText:avsMessage822(context,'gui.3559a6f15711dc8f'))),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
        FilledButton(onPressed:range==null?null:()=>Navigator.pop(ctx,range),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]);
  }));
  if(result==null||!context.mounted)return;
  final now=DockServices.of(context);
  if(!now.writable||now.playing||rev!=now.snapshot['revision'])throw StateError('字幕の編集対象が変わりました');
  now.execute({'op':'retime_caption942','id':id,'start':result.$1,'duration':result.$2,'expected_revision':rev});
}

Future<void> mergeCaptions942(BuildContext context,CaptionDraft900 draft)async{
  final s=DockServices.of(context),rev=s.snapshot['revision'],epoch=s.raster?.controls.projectEpoch;
  final ids=((s.snapshot['selection'] as List?)??[]).whereType<String>().toSet();
  final rows=rootCaptions942(s).where((c)=>ids.contains(c.id)).toList();
  if(rows.length!=ids.length||rows.length<2||rows.length>32)throw StateError('同じレーンで連続する字幕を2〜32個選んでください');
  final text=rows.map((r)=>r.text).join('\n'),style=SubtitleStyle827.restore(rows.first.style);
  final root=Directory('${(await platform.applicationDataRoot()).path}/assets');await root.create(recursive:true);
  final dir=await root.createTemp('caption-merge-');var committed=false;
  try{
    final path='${dir.path}/caption.png';await renderSubtitle437(text,path,style827:style);
    if(!context.mounted)throw StateError('ドックを閉じたため中止しました');
    final now=DockServices.of(context);
    if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.raster?.controls.projectEpoch!=epoch)throw StateError('字幕の選択またはプロジェクトが変わりました');
    now.execute({'op':'merge_captions942','ids':rows.map((r)=>r.id).toList(),'text':text,
      'style':style.name,'path':path,'expected_revision':rev});
    committed=true;
    draft.setStyle(style);draft.setText(text);
  }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}
