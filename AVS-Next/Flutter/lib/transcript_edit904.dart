import 'avs_language822.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'platform/native_library.dart' as platform;
import 'property_docks.dart';
import 'subtitles436.dart';

class TranscriptCue904 {
 const TranscriptCue904(this.start,this.duration,this.text);
 final int start,duration;
 final String text;
}
class TranscriptDraft904 {
 const TranscriptDraft904(this.id,this.revision,this.tick,this.epoch,this.rows);
 final String id;
 final int revision,tick;
 final Object? epoch;
 final List<TranscriptCue904> rows;
}
List<TranscriptCue904> transcriptCues904(List<Json> raw){
 if(raw.isEmpty||raw.length>6000)throw const FormatException('表示できる文字起こしがありません');
 final rows=<TranscriptCue904>[];
 var previous=0;
 for(final item in raw){
   final start=item['start'],duration=item['duration'],text=item['text'];
   if(start is! int||duration is! int||text is! String||start<previous||duration<=0||
     text.trim().isEmpty||text.contains('\u0000')){
     throw const FormatException('文字起こしの時間または原文が不正です');
   }
   rows.add(TranscriptCue904(start,duration,text));
   previous=start+duration;
 }
 return List.unmodifiable(rows);
}
int transcriptAt904(List<TranscriptCue904> rows,int tick){
 final index=rows.indexWhere((row)=>row.start+row.duration>tick);
 return index<0?rows.length-1:index;
}
const transcriptBatchLimit904=8;

typedef ApplyTranscript904=Future<void> Function(BuildContext,TranscriptDraft904,int,int,SubtitleStyle827);
bool validTranscript904(DockServices services,TranscriptDraft904 d){
 final nodes=selectedPlacements(services);
 return services.writable&&!services.playing&&services.ai?.busy!=true&&services.raster?.controls.projectEpoch==d.epoch&&
   services.snapshot['revision']==d.revision&&services.snapshot['tick']==d.tick&&
   nodes.length==1&&nodes.single['id']==d.id&&services.transfers.editable(d.id);
}
Future<void> publishTranscript904(BuildContext context,TranscriptDraft904 draft,int offset,int count,SubtitleStyle827 style)async{
 void check(){
   if(!context.mounted||!validTranscript904(DockServices.of(context),draft))throw StateError('文字起こしを取得したときの対象・再生位置・プロジェクトが変わりました');
 }
 if(offset<0||count<1||count>transcriptBatchLimit904||offset+count>draft.rows.length)throw const FormatException('テロップ範囲が不正です');
 check();
 final root=Directory((await platform.applicationDataRoot()).path+'/assets');await root.create(recursive:true);
 final dir=await root.createTemp('transcript904-');var committed=false;
 try{
   final paths=<String>[];
   for(var i=0;i<count;i++){
     check();
     final path=dir.path+'/subtitle-'+i.toString()+'.png';
     await renderSubtitle437(draft.rows[offset+i].text,path,style827:style);
     paths.add(path);
   }
   check();
   DockServices.of(context).execute({'op':'publish_transcript_selection904','id':draft.id,
     'expected_revision':draft.revision,'expected_tick':draft.tick,'offset':offset,'count':count,'paths':paths,'style':style.name});
   committed=true;
 }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
}

class TranscriptEditCard904 extends StatefulWidget {
 const TranscriptEditCard904({super.key,this.apply=publishTranscript904});
 final ApplyTranscript904 apply;
 @override State<TranscriptEditCard904> createState()=>_TranscriptEditCard904State();
}
class _TranscriptEditCard904State extends State<TranscriptEditCard904>{
 TranscriptDraft904? draft;
 int offset=0,count=1;
 SubtitleStyle827 style=SubtitleStyle827.white;
 bool applying=false;
 String? result;
 void notice(Object error)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error.toString())));
 @override Widget build(BuildContext context){
   final services=DockServices.of(context),nodes=selectedPlacements(services);
   final id=nodes.length==1?nodes.single['id'] as String?:null;
   final a=nodes.length==1?placementAsset(services,nodes.single):null;
   final legacy=a?['legacy'],analysis=legacy is Map?legacy['MediaAnalysis']:null;
   final saved=analysis is Map&&analysis['segments'] is List&&(analysis['segments'] as List).isNotEmpty;
   final sourceKind=a?['kind'];
   final available=id!=null&&['video','audio'].contains(sourceKind)&&saved&&services.subtitlePlan827!=null&&
     services.writable&&!services.playing&&services.ai?.busy!=true&&!applying&&services.transfers.editable(id);
   final current=draft, valid=current!=null&&validTranscript904(services,current)&&!applying;
   final rate=(services.project['tick_rate'] as int?)??1000;
   String fmt(int ticks)=>(ticks/rate).toStringAsFixed(3);
   return ExpansionTile(key:const ValueKey('transcript-edit-904'),title: Text(avsMessage822(context,'gui.b86195cf619a3313')),
     subtitle: Text(avsMessage822(context,'gui.2ddf9af8aa6edfcc')),children:[
     TextButton(onPressed:available?(){
       try{
         final tick=services.snapshot['tick'] as int;
         final rows=transcriptCues904(services.subtitlePlan827!(id));
         setState((){
           draft=TranscriptDraft904(id,services.snapshot['revision'] as int,tick,services.raster?.controls.projectEpoch,rows);
           offset=transcriptAt904(rows,tick);
           count=(rows.length-offset).clamp(1,transcriptBatchLimit904).toInt();
           style=services.caption900?.style??SubtitleStyle827.white;
           result=null;
         });
       }catch(e){setState(()=>draft=null);notice(e);}
     }:null,child: Text(avsMessage822(context,'gui.2d3dcbf946943c01'))),
     if(!saved&&['video','audio'].contains(sourceKind))TextButton(onPressed:services.openDock==null?null:()=>services.openDock!('映像・音声解析'),
       child: Text(avsMessage822(context,'gui.de5e2d7b6662d00c'))),
     if(current!=null)...[
       Text(avsMessage822(context,'gui.e17d4e2b866f350a')+(offset+1).toString()+'〜'+(offset+count).toString()+' / '+current.rows.length.toString()+avsMessage822(context,'gui.d8e700c0004f9010')),
       if(!valid&&!applying) Text(avsMessage822(context,'gui.4790521f8e6c078a')),
       Wrap(spacing:8,children:[
         IconButton(tooltip:avsMessage822(context,'gui.e5a26df659149050'),onPressed:valid&&offset>0?()=>setState((){offset=0;count=(current.rows.length).clamp(1,count).toInt();}):null,icon:const Icon(Icons.first_page)),
         IconButton(tooltip:avsMessage822(context,'gui.7ba470338659f02f'),onPressed:valid&&offset>0?()=>setState(()=>offset--):null,icon:const Icon(Icons.chevron_left)),
         IconButton(tooltip:avsMessage822(context,'gui.f828ccf598379b25'),onPressed:valid&&offset+1<current.rows.length?()=>setState((){offset++;count=(current.rows.length-offset).clamp(1,count).toInt();}):null,icon:const Icon(Icons.chevron_right)),
         TextButton(onPressed:valid&&offset+count<current.rows.length?()=>setState((){offset+=count;count=(current.rows.length-offset).clamp(1,count).toInt();}):null,child: Text(avsMessage822(context,'gui.5a716b645447d530'))),
       ]),
       DropdownButton<int>(value:count,items:[for(var n=1;n<=transcriptBatchLimit904&&n<=current.rows.length-offset;n++)DropdownMenuItem(value:n,child:Text(n.toString()+avsMessage822(context,'gui.d8e700c0004f9010')))],
         onChanged:valid?(n){if(n!=null)setState(()=>count=n);}:null),
       DropdownButton<SubtitleStyle827>(value:style,items:[for(final v in SubtitleStyle827.values)DropdownMenuItem(value:v,child:Text(v.label))],
         onChanged:valid?(v){if(v!=null)setState(()=>style=v);}:null),
       for(final row in current.rows.skip(offset).take(count))
         ListTile(dense:true,title:Text(row.text),subtitle:Text(fmt(row.start)+' 〜 '+fmt(row.start+row.duration)+avsMessage822(context,'gui.ace17c0fca3dfa48'))),
       if(applying)const LinearProgressIndicator(),
       Wrap(spacing:8,children:[
         FilledButton(onPressed:valid?()async{
           setState(()=>applying=true);
           try{await widget.apply(context,current,offset,count,style);
             if(mounted)setState((){result=count.toString()+' 行を配置しました。Undo 1回で戻せます。';draft=null;});
           }catch(e){if(mounted)notice(e);}
           finally{if(mounted)setState(()=>applying=false);}
         }:null,child: Text(avsMessage822(context,'gui.6e9ca336d354c217'))),
         TextButton(onPressed:applying?null:()=>setState(()=>draft=null),child: Text(avsMessage822(context,'gui.028c698ded73ddb3'))),
       ]),
     ],
     if(result!=null)Text(result!),
   ]);
 }
}
