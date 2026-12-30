import 'ai_edit_command_l10n.dart';
import 'avs_language822.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'digest_export_controls917.dart' show formatDigestExportTime917;
import 'dock_services.dart';
import 'property_docks.dart';
import 'subtitles436.dart';
import 'transcript_highlights909.dart';

class _Scope920 {
 const _Scope920(this.ids,this.revision,this.tick,this.epoch);
 final List<String> ids;
 final int revision,tick;
 final Object? epoch;
 bool same(_Scope920? other)=>other!=null&&revision==other.revision&&tick==other.tick&&
    epoch==other.epoch&&listEquals(ids,other.ids);
}

class _Candidate920 {
 const _Candidate920(this.placement,this.name,this.cue);
 final String placement,name;
 final HighlightCue909 cue;
 Json get wire=>Map<String,dynamic>.unmodifiable({'id':placement,'cue_id':cue.id});
}


class DigestChat923 {
 const DigestChat923(this.kind,this.text);
 final String kind,text;
 static DigestChat923? parse(String value){
   final text=value.trim();
   final mapped=avsLocalEditIntent(text);
if(mapped=='ダイジェスト案を適用')return DigestChat923('apply',text);
if(mapped=='ダイジェスト案を破棄')return DigestChat923('cancel',text);
if(RegExp(r'^ダイジェスト案(?:を)?適用[。！]?$').hasMatch(text))return DigestChat923('apply',text);
   if(RegExp(r'^ダイジェスト案(?:を)?(?:破棄|取消|取り消し)[。！]?$').hasMatch(text))return DigestChat923('cancel',text);
   if(RegExp(r'^ダイジェスト候補(?:を表示)?[。！]?$').hasMatch(text))return DigestChat923('list',text);
   if(text.startsWith('ダイジェスト候補：')||text.startsWith('ダイジェスト候補:'))return DigestChat923('select',text);
   final instruction=text.split('\n').first;
   if(!instruction.contains('ダイジェスト')||!RegExp(r'複数|選択|素材').hasMatch(instruction)||
      !RegExp(r'作[る成っ]|まとめ|ダイジェスト(?:に|化|案)').hasMatch(instruction))return null;
   return DigestChat923('draft',text);
 }
}

class MultiDigestCard920 extends StatefulWidget{
 const MultiDigestCard920({super.key,this.chatBuilder923});
 final Widget Function(MultiDigestCardState920 state,Widget preview)? chatBuilder923;
 @override State<MultiDigestCard920> createState()=>MultiDigestCardState920();
}
class MultiDigestCardState920 extends State<MultiDigestCard920> {
 _Scope920? _scope;
 List<_Candidate920> _candidates=const [];
 final _ordered=<_Candidate920>[];
 Json? _review,_captionReview,_chapterReview;
 List<Json>? _approvedTitles;
 final _titleEdits=<(String,String),String>{};
 bool _withCaptions=false,_withChapters=false,_working=false;
 SubtitleStyle827 _style=SubtitleStyle827.white;
 void _invalidate(){_review=null;_captionReview=null;_chapterReview=null;_approvedTitles=null;}

 bool _forbiddenTitleChar(int v)=>v<32||(v>=127&&v<=159)||v==0x2028||v==0x2029||
   v==0x061c||v==0x200e||v==0x200f||(v>=0x202a&&v<=0x202e)||(v>=0x2066&&v<=0x2069);
 (String,String) _titleKey(_Candidate920 c)=>(c.placement,c.cue.id);
 String _title(_Candidate920 c){
   final edited=_titleEdits[_titleKey(c)];
   if(edited!=null)return edited;
   final clean=String.fromCharCodes(c.cue.text.runes.map((v)=>_forbiddenTitleChar(v)?32:v))
      .replaceAll(RegExp(r'\s+',unicode:true),' ').trim();
   final title=String.fromCharCodes(clean.runes.take(32)).trim();
   return title.isEmpty?'チャプター':title;
 }
 bool _titleValid(String text){
   final title=text.trim();
   return title.isNotEmpty&&title.runes.length<=120&&utf8.encode(title).length<=512&&
     !text.runes.any(_forbiddenTitleChar);
 }
 bool get _titlesValid{
   if(!_withChapters)return true;
   final titles=_ordered.map(_title).toList();
   return titles.every(_titleValid)&&titles.map((v)=>v.trim().toLowerCase()).toSet().length==titles.length;
 }
 List<Json> _titleItems()=>List<Json>.unmodifiable(_ordered.map((c)=>Map<String,dynamic>.unmodifiable({
   'id':c.placement,'cue_id':c.cue.id,'title':_title(c).trim(),
 })));

 static bool _sameWire(Object? a,Object? b){
   if(a is List&&b is List){
     if(a.length!=b.length)return false;
     for(var i=0;i<a.length;i++){if(!_sameWire(a[i],b[i]))return false;}
     return true;
   }
   if(a is Map&&b is Map){
     if(a.length!=b.length)return false;
     return a.keys.every((k)=>b.containsKey(k)&&_sameWire(a[k],b[k]));
   }
   return a==b;
 }

 bool _stale=false;
 String? _status;

 _Scope920? _current(DockServices s) {
   final rows=selectedPlacements(s),revision=s.snapshot['revision'],tick=s.snapshot['tick'];
   if(rows.length<2||rows.length>3||revision is! int||tick is! int)return null;
   final ids=<String>[];
   for(final row in rows){
     final id=row['id'],asset=placementAsset(s,row);
     if(id is! String||id.isEmpty||!['audio','video'].contains(asset?['kind'])||
        row['parent']!=null||!s.transfers.editable(id))return null;
     ids.add(id);
   }
   if(ids.toSet().length!=ids.length)return null;
   return _Scope920(List<String>.unmodifiable(ids..sort()),revision,tick,s.raster?.controls.projectEpoch);
 }

 bool _valid(DockServices s)=>!_stale&&_scope?.same(_current(s))==true&&s.writable&&!s.playing&&!s.busy&&!_working;

 bool get _orderedValid {
   final scope=_scope;
   if(scope==null||_ordered.length<2||_ordered.length>3||
      !setEquals(_ordered.map((v)=>v.placement).toSet(),scope.ids.toSet()))return false;
   for(var i=0;i<_ordered.length;i++){
     for(var j=i+1;j<_ordered.length;j++){
       final a=_ordered[i],b=_ordered[j];
       if(a.placement==b.placement&&a.cue.start<b.cue.end&&b.cue.start<a.cue.end)return false;
     }
   }
   return true;
 }

 List<Json> _items()=>List<Json>.unmodifiable(_ordered.map((v)=>v.wire));

 void _load(BuildContext context){
   final s=DockServices.of(context),scope=_current(s),load=s.planMultiDigestCues920;
   try{
     if(scope==null||load==null||!s.writable||s.playing||s.busy||_working)throw StateError('素材の選択を確認してください。');
     final found=load(scope.ids),raw=found['sources'],rate=s.project['tick_rate'] as int? ?? 1000;
     if(raw is! List||raw.length!=scope.ids.length)throw const FormatException('候補の素材一覧が不正です。');
     final choices=<_Candidate920>[],seen=<String>{};
     for(final row in raw){
       if(row is! Map)throw const FormatException('候補の素材形式が不正です。');
       final id=row['id'],name=row['name'],total=row['total'];
       if(id is! String||!scope.ids.contains(id)||!seen.add(id)||name is! String||name.trim().isEmpty||
          total is! int||total<0||total>6000)throw const FormatException('候補の素材を確認できません。');
       final cues=parseHighlightCues909(row['cues'],rate);
       if(total<cues.length)throw const FormatException('候補件数が一致しません。');
       choices.addAll(cues.map((v)=>_Candidate920(id,name,v)));
     }
     setState((){
       _scope=scope;_candidates=List<_Candidate920>.unmodifiable(choices);_ordered.clear();_titleEdits.clear();_invalidate();_stale=false;
       _status=choices.map((v)=>v.placement).toSet().length!=scope.ids.length?
         '一部の素材に保存済みの文字起こし候補がありません。選んだ素材すべてから候補を選べることを確認してください。':null;
     });
   }catch(e){
     setState((){_scope=null;_candidates=const [];_ordered.clear();_titleEdits.clear();_invalidate();_stale=false;
       _status='保存済みの候補を確認できませんでした：$e';});
   }
 }

 Json _approved(Json raw) {
   const invalid=FormatException('配置先の時間、順番、または素材が確認内容と一致しません。');
   final start=raw['start'],end=raw['end'],length=raw['duration'],lane=raw['lane_name'],clips=raw['clips'];
   if(raw.length!=6||start is! int||start<0||end is! int||length is! int||end-start!=length||
      length<=0||_ordered.any((v)=>start<v.cue.end)||raw['lane']!='new'||
      lane is! String||lane.trim().isEmpty||lane.length>128||clips is! List||clips.length!=_ordered.length)throw invalid;
   var position=start;
   final exact=<Json>[];
   bool positive(Object? v)=>v is num&&v.isFinite&&v>0;
   for(var i=0;i<clips.length;i++){
     final row=clips[i],source=_ordered[i];
     if(row is! Map<String,dynamic>||row.length!=8||row['id']!=source.placement||row['cue_id']!=source.cue.id||
        row['start'] is! int||row['start']!=position||row['duration'] is! int||row['duration']!=source.cue.duration||
        row['source_in'] is! int||row['source_end'] is! int||
        (row['source_in'] as int)<0||(row['source_end'] as int)<=(row['source_in'] as int)||
        !positive(row['speed_start'])||!positive(row['speed_end']))throw invalid;
     position+=source.cue.duration;
     if(position<start)throw invalid;
     exact.add(Map<String,dynamic>.unmodifiable(row));
   }
   if(position!=end)throw invalid;
   return Map<String,dynamic>.unmodifiable({...raw,'clips':List<Json>.unmodifiable(exact)});
 }

 (Json,Json) _approvedCaptions(Json raw){
   const invalid=FormatException('テロップの原文や時刻が、確認した素材と一致しません。');
   final digest=raw['digest'],lane=raw['caption_lane_name'],rows=raw['captions'];
   if(raw.length!=4||digest is! Json||lane is! String||lane.trim().isEmpty||lane.length>128||
      raw['style']!=_style.name||rows is! List||rows.length!=_ordered.length)throw invalid;
   final plan=_approved(digest),clips=plan['clips'] as List<Json>,exact=<Json>[];
   for(var i=0;i<rows.length;i++){
     final row=rows[i],clip=clips[i];
     if(row is! Json||row.length!=7||row['id']!=clip['id']||row['cue_id']!=clip['cue_id']||
        row['start'] is! int||row['start']!=clip['start']||
        row['duration'] is! int||row['duration']!=clip['duration'])throw invalid;
     final text=row['text'],sourceStart=row['source_start'],sourceEnd=row['source_end'];
     if(text is! String||text.trim().isEmpty||text.runes.length>512||
        utf8.encode(text).length>2048||text.contains('\u0000')||
        sourceStart is! num||sourceEnd is! num||!sourceStart.isFinite||!sourceEnd.isFinite||
        sourceStart<0||sourceEnd<=sourceStart||sourceEnd>3600.1)throw invalid;
     exact.add(Map<String,dynamic>.unmodifiable(row));
   }
   return (plan,Map<String,dynamic>.unmodifiable({...raw,'digest':plan,'captions':List<Json>.unmodifiable(exact)}));
 }

 (Json,Json?,Json) _approvedChapters(Json raw,List<Json> requested){
   const invalid=FormatException('チャプターの名前・順番・時刻が、確認した素材と一致しません。');
   final digest=raw['digest'],captions=raw['captions'],chapters=raw['chapters'];
   if(raw.length!=3||digest is! Json||chapters is! List||chapters.length!=requested.length)throw invalid;
   final media=_approved(digest),clips=media['clips'] as List<Json>;
   Json? captionReceipt;
   if(_withCaptions){
     if(captions is! Json)throw invalid;
     final (inside,receipt)=_approvedCaptions(captions);
     if(!_sameWire(inside,media))throw invalid;
     captionReceipt=receipt;
   }else if(captions!=null){throw invalid;}
   final exact=<Json>[];
   for(var i=0;i<chapters.length;i++){
     final row=chapters[i],expected=requested[i];
     if(row is! Json||row.length!=4||row['id']!=expected['id']||row['cue_id']!=expected['cue_id']||
        row['title']!=expected['title']||row['tick'] is! int||row['tick']!=clips[i]['start'])throw invalid;
     exact.add(Map<String,dynamic>.unmodifiable(row));
   }
   return (media,captionReceipt,Map<String,dynamic>.unmodifiable({...raw,'digest':media,
     'captions':captionReceipt,'chapters':List<Json>.unmodifiable(exact)}));
 }

 void _preview(BuildContext context){
   final s=DockServices.of(context),preview=s.previewMultiDigest920;
   try{
     if(!_valid(s)||!_orderedValid||preview==null)throw StateError('素材・候補・再生位置を確認してください。');
     final captions=s.previewMultiDigestCaptions921,ids=_items();
     if(_withChapters){
       final chapterPreview=s.previewMultiDigestChapters922;
       if(chapterPreview==null||s.applyMultiDigestChapters922==null||!_titlesValid){
         throw StateError('各チャプターに異なる名前を付けてください。');
       }
       final titles=_titleItems();
       final (timing,subtitleReceipt,exact)=_approvedChapters(chapterPreview(ids,titles,_withCaptions?_style:null),titles);
       setState((){_review=timing;_captionReview=subtitleReceipt;_chapterReview=exact;
         _approvedTitles=titles;_status=null;});
     }else if(_withCaptions){
       if(captions==null||s.applyMultiDigestCaptions921==null)throw StateError('テロップを追加できる環境ではありません。');
       final (plan,receipt)=_approvedCaptions(captions(ids,_style));
       setState((){_review=plan;_captionReview=receipt;_status=null;});
     }else{
       final plan=_approved(preview(ids));
       setState((){_review=plan;_captionReview=null;_status=null;});
     }
   }catch(e){
     setState((){_invalidate();_status='配置先を確認できませんでした：$e';});
   }
 }

 Future<void> _apply(BuildContext context,Json plan)async{
   final s=DockServices.of(context),scope=_scope,apply=s.applyMultiDigest920,
     applyCaptions=s.applyMultiDigestCaptions921,receipt=_captionReview,
     applyChapters=s.applyMultiDigestChapters922,chapters=_chapterReview,titles=_approvedTitles;
   try{
     if(scope==null||apply==null||!_valid(s)||!_orderedValid||!identical(plan,_review)||
        _withCaptions!=(receipt!=null)||_withChapters!=(chapters!=null))throw StateError('確認後に選択や編集状態が変わりました。');
     final ids=_items();
     if(chapters!=null){
       if(applyChapters==null||titles==null||!_titlesValid||!_sameWire(titles,_titleItems())||
          (_withCaptions&&receipt?['style']!=_style.name))throw StateError('チャプターやテロップの設定が変わりました。');
       setState((){_working=true;_status='確認済みのチャプターを追加しています。';});
       await applyChapters(ids,titles,chapters,scope.revision,scope.tick,_withCaptions?_style:null);
     }else if(receipt==null){
       apply(ids,plan,scope.revision,scope.tick);
     }else{
       if(applyCaptions==null||receipt['style']!=_style.name)throw StateError('確認したテロップの設定が変わりました。');
       setState((){_working=true;_status='確認済みのテロップを作成しています。';});
       await applyCaptions(ids,receipt,scope.revision,scope.tick,_style);
     }
     if(mounted)setState((){
       _scope=null;_candidates=const [];_ordered.clear();_invalidate();
       _withCaptions=false;_withChapters=false;_titleEdits.clear();_style=SubtitleStyle827.white;
       _status=chapters!=null?
         '見どころとチャプターマーカーを追加しました。元の配置は変更していません。Undoで一括で戻せます。':
         receipt==null?
         '確認した順番で新規レーンに追加しました。元の配置は変更していません。Undoで一括で戻せます。':
         '見どころとテロップを新規レーンに追加しました。元の配置は変更していません。Undoで一括で戻せます。';
     });
   }catch(e){
     if(mounted)setState((){_invalidate();_status='ダイジェストは追加されませんでした。配置先をもう一度確認してください：$e';});
   }finally{if(mounted&&_working)setState(()=>_working=false);}
 }


 bool get chatWorking923=>_working||_chatPlanning923;
 bool _chatPlanning923=false;

 Future<void> sendChat923(DigestChat923 request)async{
   if(!mounted||chatWorking923)return;
   final ctx=context,s=DockServices.of(ctx);
   final rate=(s.project['tick_rate'] as int?)??1000;
   String time(int tick)=>formatDigestExportTime917(tick,rate);
   try{
     if(request.kind=='cancel'){
       setState((){_scope=null;_candidates=const [];_ordered.clear();_titleEdits.clear();_invalidate();_status='ダイジェスト案を破棄しました。';});
       return;
     }
     if(request.kind=='apply'){
       final review=_review;
       if(review==null)throw StateError('未適用のダイジェスト案がありません。');
       await _apply(ctx,review);
       return;
     }
     if(request.kind=='list'||request.kind=='draft')_load(ctx);
     if(!_valid(s))throw StateError(_status??'停止中のタイムラインで、編集できる音声・動画を2～3素材選び直してください。');
     final numbered=_candidates;
     if(request.kind=='list'){
       if(numbered.isEmpty)throw StateError('保存済み文字起こしがありません。');
       // Keep the response bounded; these are the same immutable candidates
       // that later numbered edits are checked against.
       final lines=<String>[
         for(final (i,v) in numbered.indexed)
           '#${i+1} ${v.name}（${time(v.cue.start)}～${time(v.cue.end)}）：${String.fromCharCodes(v.cue.text.runes.take(120))}',
       ];
       setState(()=>_status='候補番号を使う順に入力してください（例：ダイジェスト候補：#2 #1、字幕付き）。\n'+lines.join('\n'));
       return;
     }
     final lines=request.text.split('\n'),options=lines.first;
     if(RegExp(r'ナレーション|章見出し|画面見出し|自動適用|元(?:の)?(?:素材|動画)(?:を|から)(?:削除|消)').hasMatch(options)){
       throw const FormatException('この複数素材ダイジェストでは、冒頭ナレーション・画面見出し・自動適用・元素材削除はできません。');
     }
     final captionsOff=RegExp(r'(?:字幕|テロップ)(?:なし|不要|は不要|はなし|を(?:付けない|つけない|入れない))').hasMatch(options);
     final chaptersOff=RegExp(r'(?:チャプター|章マーカー)(?:なし|不要|は不要|はなし|を(?:付けない|つけない|入れない))').hasMatch(options);
     final captions=RegExp(r'字幕|テロップ').hasMatch(options)&&!captionsOff;
     var chapters=RegExp(r'チャプター|章マーカー').hasMatch(options)&&!chaptersOff;
     var style=SubtitleStyle827.white;
     final requestedStyle=RegExp(r'スタイル\s*[:：]\s*(白|標準|ミント|琥珀|紙面|コーション)(?:\s|[、。]|$)').firstMatch(options);
     if(options.contains('スタイル')){
       if(!captions||requestedStyle==null)throw const FormatException('字幕付きで、スタイル：白／ミント／琥珀／紙面／コーション のいずれかを指定してください。');
       style=const {'白':SubtitleStyle827.white,'標準':SubtitleStyle827.white,'ミント':SubtitleStyle827.mint,
         '琥珀':SubtitleStyle827.amber,'紙面':SubtitleStyle827.paper,'コーション':SubtitleStyle827.caution}[requestedStyle.group(1)]!;
     }
     final selected=<_Candidate920>[];
     final numbers=RegExp(r'#([1-9][0-9]*)').allMatches(options).map((m)=>int.tryParse(m[1]!)).toList();
     if(numbers.isNotEmpty||request.kind=='select'){
       if(numbers.length<2||numbers.length>3||numbers.toSet().length!=numbers.length||
           numbers.any((i)=>i==null||i>numbered.length))throw const FormatException('異なる有効な候補番号を2～3件、使う順に指定してください。');
       selected.addAll(numbers.map((i)=>numbered[i!-1]));
     }else{
       final useAi=RegExp(r'AIに(?:選|任)|AIで(?:選|見どころ)|おまかせ|見どころを選',caseSensitive:false).hasMatch(options);
       final scope=_scope!;
       final rows=selectedPlacements(s);
       final ai=s.ai;
       if(useAi){
         if(ai==null||!ai.batchLlamaAvailable903)throw StateError('ローカルAIを利用できません。番号で選ぶか、実行モデルを設定してください。');
         setState((){_chatPlanning923=true;_invalidate();_status='ローカルAIが保存済み原文を比較しています。';});
         if(!await ai.batchModelPresent903())throw StateError('実行モデルを設定してから指示を送り直してください。');
       }
       for(final id in rows.map((row)=>row['id'] as String)){
         final local=numbered.where((v)=>v.placement==id).toList()..sort((a,b)=>a.cue.start.compareTo(b.cue.start));
         if(local.isEmpty)throw StateError('「${rows.firstWhere((row)=>row['id']==id)['name']}」に保存済みの候補がありません。');
         if(!useAi||local.length==1){selected.add(local.first);continue;}
         if(!mounted||!scope.same(_current(DockServices.of(ctx))))throw StateError('対象や再生位置が変わりました。');
         List<HighlightCue909>? picks;
         await ai!.planHighlights909(s.jobs,local.map((v)=>v.cue).toList(),(value){picks=value;});
         if(!mounted)return;
         if(!scope.same(_current(DockServices.of(ctx))))throw StateError('対象や再生位置が変わりました。');
         if(picks?.isNotEmpty!=true)throw StateError(ai.error.isEmpty?'AIが候補を選べませんでした。':ai.error);
         selected.add(local.singleWhere((v)=>v.cue.id==picks!.first.id));
       }
       if(!mounted)return;
       if(!scope.same(_current(DockServices.of(ctx))))throw StateError('対象や再生位置が変わりました。');
     }
     final titles=<(String,String),String>{};
     for(final line in lines.skip(1)){
       if(line.trim().isEmpty)continue;
       final m=RegExp(r'^\s*章([1-3])\s*[:：]\s*「([^」]+)」\s*$').firstMatch(line);
       final i=m==null?-1:int.parse(m[1]!)-1;
       if(i<0||i>=selected.length||!_titleValid(m![2]!))throw const FormatException('章名は改行して、章1：「名前」 の形で指定してください。');
       if(chaptersOff||titles.containsKey(_titleKey(selected[i])))throw const FormatException('章の設定が競合しています。');
       chapters=true;
       titles[_titleKey(selected[i])]=m[2]!;
     }
     if(!mounted)return;
     setState((){_ordered..clear()..addAll(selected);_withCaptions=captions;_withChapters=chapters;
       _style=style;_titleEdits..clear()..addAll(titles);_invalidate();});
     _preview(ctx);
   }catch(e){
     if(mounted)setState((){_invalidate();_status='ダイジェスト案は適用していません：$e';});
   }finally{if(mounted&&_chatPlanning923)setState(()=>_chatPlanning923=false);}
 }


 Widget _chatPreview923(BuildContext context){
   final s=DockServices.of(context),rate=s.project['tick_rate'] as int? ?? 1000;
   String time(int v)=>formatDigestExportTime917(v,rate);
   final reviewed=_review;
   final subtitleRows=(_captionReview?['captions'] as List?)??const [];
   final chapterRows=(_chapterReview?['chapters'] as List?)??const [];
   if(_status==null&&reviewed==null)return const SizedBox.shrink();
   return Card(key:const ValueKey('digest-chat-923-preview'),child:Padding(padding:const EdgeInsets.all(8),child:
     Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       if(_status case final status?)SelectableText(status,key:const ValueKey('multi-digest-920-status')),
       if(chatWorking923)const LinearProgressIndicator(),
       if(reviewed!=null)...[
          Text(avsMessage822(context,'gui.4ee6bf29300bae75')),
         Text(avsFormat822(context,'format.0f18d3a0363bae17',{'v1': (reviewed['lane_name']).toString(), 'v2': (time(reviewed['start'] as int)).toString(), 'v3': (time(reviewed['end'] as int)).toString()})),
         for(final (i,row) in (reviewed['clips'] as List<Json>).indexed)
           Text('${i+1}. ${_ordered[i].name}：${time(row['source_in'] as int)} ～ ${time(row['source_end'] as int)} → ${time(row['start'] as int)} ～ ${time((row['start'] as int)+(row['duration'] as int))}'),
         if(subtitleRows.isNotEmpty)Text(avsFormat822(context,'format.d43235a5068fc6f3',{'v1': (_style.label).toString()})),
         for(final row in subtitleRows)Text('${time(row['start'] as int)}：${row['text']}'),
         if(chapterRows.isNotEmpty) Text(avsMessage822(context,'gui.ed2b4baa126f3bd3')),
         for(final row in chapterRows)Text('${time(row['tick'] as int)}：${row['title']}'),
          Text(avsMessage822(context,'gui.92dd08dc02a65375')),
         if(_stale) Text(avsMessage822(context,'gui.cc653ba3dfb9d998')),
       ],
     ])));
 }

 @override Widget build(BuildContext context){
   final s=DockServices.of(context),current=_current(s);
   if(_scope!=null&&!_scope!.same(current))_stale=true;
   final chat=widget.chatBuilder923;
   if(chat!=null)return chat(this,_chatPreview923(context));
   if(current==null||s.planMultiDigestCues920==null||s.previewMultiDigest920==null||s.applyMultiDigest920==null)return const SizedBox.shrink();
   final captionUi=s.previewMultiDigestCaptions921!=null&&s.applyMultiDigestCaptions921!=null;
   final chapterUi=s.previewMultiDigestChapters922!=null&&s.applyMultiDigestChapters922!=null;
   final valid=_valid(s),rate=s.project['tick_rate'] as int? ?? 1000;
   String time(int tick)=>formatDigestExportTime917(tick,rate);
   return ExpansionTile(key:const ValueKey('multi-digest-920'),title: Text(avsMessage822(context,'gui.64434264200b84eb')),
     subtitle: Text(avsMessage822(context,'gui.da4e41ecd0534a9c')),
     children:[
        Text(avsMessage822(context,'gui.c47aa52fe6c310df')),
       TextButton(key:const ValueKey('multi-digest-920-load'),
         onPressed:s.writable&&!s.playing&&!s.busy&&!_working?()=>_load(context):null,
         child: Text(avsMessage822(context,'gui.d9f4db0429fb80d0'))),
       if(_stale) Text(avsMessage822(context,'gui.2c7165cb48af756a')),
       for(final choice in _candidates)
         CheckboxListTile(key:ValueKey('multi-digest-920-cue-${choice.placement}-${choice.cue.id}'),
           value:_ordered.contains(choice),
           onChanged:valid&&(_ordered.contains(choice)||_ordered.length<3)?(v)=>setState((){
             _invalidate();if(v==true){if(!_ordered.contains(choice))_ordered.add(choice);}else{_ordered.remove(choice);}
           }):null,
           title:Text(choice.cue.text),
           subtitle:Text(avsFormat822(context,'format.3915d816b668e274',{'v1': (choice.name).toString(), 'v2': (time(choice.cue.start)).toString(), 'v3': (time(choice.cue.end)).toString()}))),
       for(var i=0;i<_ordered.length;i++)
         ListTile(title:Text('${i+1}. ${_ordered[i].name}：${_ordered[i].cue.text}'),
           trailing:Row(mainAxisSize:MainAxisSize.min,children:[
             IconButton(key:ValueKey('multi-digest-920-up-$i'),icon:const Icon(Icons.arrow_upward),tooltip:avsMessage822(context,'gui.25fa8953067c8ed1'),
               onPressed:valid&&i>0?()=>setState((){_invalidate();_ordered.insert(i-1,_ordered.removeAt(i));}):null),
             IconButton(key:ValueKey('multi-digest-920-down-$i'),icon:const Icon(Icons.arrow_downward),tooltip:avsMessage822(context,'gui.77d5335527fe9d1b'),
               onPressed:valid&&i<_ordered.length-1?()=>setState((){_invalidate();_ordered.insert(i+1,_ordered.removeAt(i));}):null),
           ])),
       if(captionUi&&_candidates.isNotEmpty)...[
         SwitchListTile(key:const ValueKey('multi-digest-921-captions'),value:_withCaptions,
           title: Text(avsMessage822(context,'gui.ed9a9cc696ab717b')),
           subtitle: Text(avsMessage822(context,'gui.c031702846fd9a46')),
           onChanged:valid?(v)=>setState((){_withCaptions=v;_invalidate();}):null),
         if(_withCaptions)...[
            Text(avsMessage822(context,'gui.31244282d553c12c')),
           DropdownButton<SubtitleStyle827>(key:const ValueKey('multi-digest-921-style'),value:_style,
             items:[for(final v in SubtitleStyle827.values)DropdownMenuItem(value:v,child:Text(v.label))],
             onChanged:valid?(v){if(v!=null&&v!=_style)setState((){_style=v;_invalidate();});}:null),
         ],
       ],
       if(chapterUi&&_candidates.isNotEmpty)...[
         SwitchListTile(key:const ValueKey('multi-digest-922-chapters'),value:_withChapters,
           title: Text(avsMessage822(context,'gui.36d91c96c6343ef7')),
           subtitle: Text(avsMessage822(context,'gui.8560a8037fe4b5d1')),
           onChanged:valid?(v)=>setState((){_withChapters=v;_invalidate();}):null),
         if(_withChapters)...[
           for(final (i,c) in _ordered.indexed)
             TextFormField(key:ValueKey(('multi-digest-922-title',c.placement,c.cue.id)),initialValue:_title(c),
               enabled:valid,maxLength:120,decoration:InputDecoration(labelText:avsFormat822(context,'format.5b65133d8fe2a755',{'v1': (i + 1).toString(), 'v2': (c.name).toString()}),
                 errorText:_titleValid(_title(c))?null:avsMessage822(context,'gui.5eb8f6c16ce64456')),
               onChanged:(v)=>setState((){_titleEdits[_titleKey(c)]=v;_invalidate();})),
           if(_ordered.isNotEmpty&&!_titlesValid) Text(avsMessage822(context,'gui.ea3bcd19bb340f2d')),
         ],
       ],
       if(_candidates.isNotEmpty)TextButton(key:const ValueKey('multi-digest-920-review'),
         onPressed:valid&&_orderedValid&&_titlesValid&&(!_withChapters||chapterUi)?()=>_preview(context):null,child: Text(avsMessage822(context,'gui.b8974663ed1fc262'))),
       if(_review case final reviewed?)...[
         Text(avsFormat822(context,'format.2b102f38b153d1d3',{'v1': (reviewed['lane_name']).toString(), 'v2': (time(reviewed['start'] as int)).toString(), 'v3': (time(reviewed['end'] as int)).toString(), 'v4': (time(reviewed['duration'] as int)).toString()}),
           key:const ValueKey('multi-digest-920-range')),
         for(final (i,row) in (reviewed['clips'] as List<Json>).indexed)
           ListTile(key:ValueKey('multi-digest-920-destination-$i'),title:Text(_ordered[i].name),
             subtitle:Text(avsFormat822(context,'format.f7e198b2e71f7d7c',{'v1': (time(row['source_in'] as int)).toString(), 'v2': (time(row['source_end'] as int)).toString(), 'v3': (time(row['start'] as int)).toString(), 'v4': (time((row['start'] as int) + (row['duration'] as int))).toString()}))),
         if(_captionReview case final captionPlan?)...[
           Text(avsFormat822(context,'format.44466eb7f8a9e5e1',{'v1': ((captionPlan['captions'] as List).length).toString(), 'v2': (captionPlan['caption_lane_name']).toString(), 'v3': (_style.label).toString()}),
             key:const ValueKey('multi-digest-921-count')),
           for(final (i,row) in (captionPlan['captions'] as List<Json>).indexed)
             ListTile(key:ValueKey('multi-digest-921-row-$i'),title:Text(row['text'] as String),
               subtitle:Text('${_ordered[i].name} ／ ${time(row['start'] as int)} ～ ${time((row['start'] as int)+(row['duration'] as int))}')),
         ],
         if(_chapterReview case final chapterPlan?)...[
            Text(avsMessage822(context,'gui.a588cbda950c1434')),
           for(final (i,row) in (chapterPlan['chapters'] as List<Json>).indexed)
             Text('${time(row['tick'] as int)}：${row['title']}（${_ordered[i].name}）',
               key:ValueKey('multi-digest-922-chapter-$i')),
         ],
          Text(avsMessage822(context,'gui.179d439dc346cf83')),
         FilledButton(key:const ValueKey('multi-digest-920-apply'),
           onPressed:valid&&(!_withCaptions||captionUi)&&(!_withChapters||chapterUi)?()=>_apply(context,reviewed):null,
           child:Text(_chapterReview!=null?avsMessage822(context,'gui.b7612689b8641972'):_captionReview==null?avsMessage822(context,'gui.7b390087ae11ad33'):avsMessage822(context,'gui.efc14215c49e51f4'))),
       ],
       if(_status case final message?)Text(message,key:const ValueKey('multi-digest-920-status')),
     ]);
 }
}
