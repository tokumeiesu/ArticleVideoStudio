
import 'package:flutter/widgets.dart';
import 'dock_services.dart';
import 'edge_silence905.dart';
import 'inner_silence906.dart';
import 'property_docks.dart';
import 'subtitles436.dart';
import 'transcript_edit904.dart';

enum SavedEditKind923 { edge,inner,captions }
class SavedEditRequest923 {
 const SavedEditRequest923(this.kind,this.action,this.text);
 final SavedEditKind923 kind;
 final String action,text;
 static SavedEditRequest923? parse(String value){
   final text=value.trim();
   if(!RegExp(r'^[^「」\n]+[。！？]?$').hasMatch(text))return null;
   final edge=RegExp(r'前後|両端|無音トリム').hasMatch(text)&&text.contains('無音');
   final inner=RegExp(r'途中|内部|中間').hasMatch(text)&&text.contains('無音');
   final captions=RegExp(r'文字起こし|同期テロップ|同期字幕').hasMatch(text)&&RegExp(r'字幕|テロップ').hasMatch(text);
   if((edge?1:0)+(inner?1:0)+(captions?1:0)!=1)return null;
   final kind=edge?SavedEditKind923.edge:inner?SavedEditKind923.inner:SavedEditKind923.captions;
   final action=RegExp(r'^.+案(?:を)?適用[。！]?$').hasMatch(text)?'apply':
     RegExp(r'^.+案(?:を)?(?:破棄|取消)[。！]?$').hasMatch(text)?'cancel':
     RegExp(r'切|カット|トリム|詰|調べ|案|作|付け|追加|置|削|除去').hasMatch(text)?'draft':null;
   if(action==null)return null;
   return SavedEditRequest923(kind,action,text);
 }
}

typedef _Apply923=Future<void> Function(BuildContext);
class _Draft923{
 const _Draft923(this.kind,this.id,this.revision,this.tick,this.epoch,this.summary,this.apply);
 final SavedEditKind923 kind;
 final String id,summary;
 final int revision,tick;
 final Object? epoch;
 final _Apply923 apply;
 bool valid(DockServices s){
   final rows=selectedPlacements(s);
   return s.writable&&!s.playing&&!s.busy&&s.ai?.busy!=true&&rows.length==1&&rows.single['id']==id&&s.transfers.editable(id)&&
      s.snapshot['revision']==revision&&s.snapshot['tick']==tick&&s.raster?.controls.projectEpoch==epoch;
 }
}

class SavedEditChat923 {
 SavedEditChat923({this.publish=publishTranscript904});
 final ApplyTranscript904 publish;
 _Draft923? _draft;
 InnerSilence906? _inner;
 static String label(SavedEditKind923 kind)=>switch(kind){
  SavedEditKind923.edge=>'前後の無音トリム',
  SavedEditKind923.inner=>'途中の無音',
  SavedEditKind923.captions=>'文字起こしテロップ',
 };
 Future<String> send(BuildContext context,SavedEditRequest923 request)async{
   final name=label(request.kind),s=DockServices.of(context);
   if(request.action=='cancel'){
     if(_draft?.kind==request.kind)_draft=null;
     if(request.kind==SavedEditKind923.inner)_inner=null;
     return '${name}案を破棄しました。';
   }
   if(request.action=='apply'){
     final draft=_draft;_draft=null;
     if(draft==null||draft.kind!=request.kind||!draft.valid(s))throw StateError('確認済みの案がないか、選択・再生位置・プロジェクトが変わりました。');
     await draft.apply(context);
     return '${name}を適用しました。Undo 1回で元に戻せます。';
   }
   _draft=null;
   if(RegExp(r'自動適用|勝手に適用|確認せず|無音以外|無音ではない').hasMatch(request.text)){
     throw StateError('この指示では下書きの確認が必要です。無音以外は変更しません。');
   }
   final rows=selectedPlacements(s),revision=s.snapshot['revision'],tick=s.snapshot['tick'];
   if(rows.length!=1||revision is! int||tick is! int||!s.writable||s.playing||s.busy||s.ai?.busy==true){
     throw StateError('編集できる動画か音声を1素材選び、再生を止めてください。');
   }
   final node=rows.single,id=node['id'],asset=placementAsset(s,node);
   if(id is! String||!s.transfers.editable(id)||!['audio','video'].contains(asset?['kind'])){
     throw StateError('対象の動画または音声を選び直してください。');
   }
   final epoch=s.raster?.controls.projectEpoch,rate=(s.project['tick_rate'] as int?)??1000;
   String seconds(int v)=>'${(v/rate).toStringAsFixed(3)} 秒';
   String summary;
   late _Apply923 apply;
   switch(request.kind){
     case SavedEditKind923.edge:
       final plan=s.planEdgeSilence905;
       if(plan==null)throw StateError('前後無音の解析は利用できません。');
       final d=EdgeSilence905.fromPlan(plan(id),node,revision,tick,epoch);
       if(!d.editable)return '削れる前後の無音がありません。変更していません。';
       summary='対象：${d.name}\n先頭で削る：${seconds(d.head)} ／ 末尾で削る：${seconds(d.tail)}\n残る範囲：${seconds(d.keepStart)} ～ ${seconds(d.keepEnd)}';
       apply=(ctx)async{DockServices.of(ctx).execute(d.commit());};
     case SavedEditKind923.inner:
       final plan=s.planInnerSilence906;
       if(plan==null)throw StateError('途中無音の解析は利用できません。');
       final numbers=RegExp(r'#([1-9][0-9]*)').allMatches(request.text).map((m)=>int.tryParse(m[1]!)).toList();
       final old=_inner;
       if(numbers.isNotEmpty&&(old==null||old.id!=id||old.revision!=revision||old.tick!=tick||old.epoch!=epoch)){
         throw StateError('先に「途中の無音を調べて」と送信し、現在の番号を確認してください。');
       }
       final d=numbers.isNotEmpty?old!:InnerSilence906.fromPlan(plan(id),node,revision,tick,epoch);
       _inner=d;
       if(d.ranges.isEmpty)return '安全に詰められる途中の無音がありません。変更していません。';
       if(numbers.toSet().length!=numbers.length||numbers.any((i)=>i==null||i>d.ranges.length)){
         throw const FormatException('一覧にある重複しない候補番号を指定してください。');
       }
       final all=request.text.contains('すべて')||request.text.contains('全部');
       final selected=Set<int>.unmodifiable(numbers.isNotEmpty?numbers.map((n)=>n!-1):
         all?Iterable<int>.generate(d.ranges.length):request.text.contains('調べ')&&d.ranges.length>1?const <int>[]:const [0]);
       final selection=d.select907(selected);
       final list=[
         for(final (i,v) in d.ranges.indexed)'#${i+1} ${seconds(v.start)}～${seconds(v.end)}${selected.contains(i)?'（選択）':''}',
         for(final v in d.blocked)'${seconds(v.span.start)}～${seconds(v.span.end)}：連動テロップを保護するため除外',
       ].join('\n');
       if(selected.isEmpty)return '対象：${d.name}\n$list\n「途中の無音 #1 #2 を詰めて」のように番号を指定してください。';
       summary='対象：${d.name}\n$list\n合計 ${seconds(selection.removedTicks)} を削る案。元ファイルと後続素材は変更しません。';
       apply=(ctx)async{DockServices.of(ctx).execute(d.commit908(selected));};
     case SavedEditKind923.captions:
       final plan=s.subtitlePlan827,legacy=asset?['legacy'],media=legacy is Map?legacy['MediaAnalysis']:null;
       if(plan==null||media is! Map||media['segments'] is! List||(media['segments'] as List).isEmpty){
         throw StateError('この素材に保存済み文字起こしがありません。');
       }
       final cues=transcriptCues904(plan(id)),d=TranscriptDraft904(id,revision,tick,epoch,cues);
       final line=RegExp(r'([0-9]+)\s*行目').firstMatch(request.text),
         quantity=RegExp(r'([0-9]+)\s*行(?!目)').firstMatch(request.text);
       final offset=line==null?transcriptAt904(cues,tick):(int.tryParse(line[1]!)??0)-1;
       if(offset<0||offset>=cues.length)throw const FormatException('その開始行は保存済み文字起こしにありません。');
       final count=quantity==null?(cues.length-offset).clamp(1,transcriptBatchLimit904).toInt():int.tryParse(quantity[1]!);
       if(count==null||count<1||count>transcriptBatchLimit904||offset+count>cues.length){
         throw const FormatException('素材の範囲内で1～8行を指定してください。');
       }
       final colors=const {'白':SubtitleStyle827.white,'標準':SubtitleStyle827.white,'ミント':SubtitleStyle827.mint,
            '琥珀':SubtitleStyle827.amber,'紙面':SubtitleStyle827.paper,'コーション':SubtitleStyle827.caution};
       final option=RegExp(r'スタイル\s*[:：]\s*(白|標準|ミント|琥珀|紙面|コーション)(?:\s|[、。]|$)').firstMatch(request.text);
       if(request.text.contains('スタイル')&&option==null)throw const FormatException('字幕スタイルを確認してください。');
       final style=colors[option?[1]]??s.caption900?.style??SubtitleStyle827.white;
       summary='対象：${node['name']??id} ／ ${style.label}\n'+[
         for(final v in cues.skip(offset).take(count))'${seconds(v.start)}～${seconds(v.start+v.duration)}：${v.text}',
       ].join('\n');
       apply=(ctx)=>publish(ctx,d,offset,count,style);
   }
   _draft=_Draft923(request.kind,id,revision,tick,epoch,summary,apply);
   return '${name}の編集差分（未適用）\n$summary\n「${name}案を適用」または「${name}案を破棄」と入力してください。';
 }
}
