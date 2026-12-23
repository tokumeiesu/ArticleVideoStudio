import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';

import 'ai_production.dart';
import 'core.dart';
import 'dock_services.dart';
import 'environment_llama_model.dart';
import 'narration_plan901.dart';
import 'speech_production.dart';
import 'production_jobs.dart';
import 'property_docks.dart';
import 'subtitles436.dart';
import 'transcript_highlights909.dart';

String suggestedChapterTitle915(String text){
 final line=text.replaceAll(RegExp(r'[\u0000-\u0020\u007f-\u009f\s]+',unicode:true),' ').trim();
 return String.fromCharCodes(line.runes.take(32)).trim();
}

bool validChapterTitle915(String text){
 final title=text.trim();
 return title.isNotEmpty&&title.runes.length<=120&&utf8.encode(title).length<=512&&
   !text.runes.any((v)=>v<32||(v>=127&&v<=159)||v==0x2028||v==0x2029);
}

class _HighlightSource909 {
 const _HighlightSource909(this.id,this.name,this.revision,this.epoch,this.ai,this.generation);
 final String id,name;
 final int revision,generation;
 final Object? epoch;
 final AiProduction ai;
}

class _HighlightExtract910 {
 const _HighlightExtract910(this.cueId,this.tick,this.plan);
 final String cueId;
 final int tick;
 final Json plan;

 static Json validate(Json raw,HighlightCue909 cue){
   final start=raw['start'],duration=raw['duration'],sourceIn=raw['source_in'],
       sourceEnd=raw['source_end'],speedStart=raw['speed_start'],speedEnd=raw['speed_end'],
       lane=raw['lane'],name=raw['lane_name'];
   bool speedOk(Object? v)=>v is num&&v.isFinite&&v>0;
   if(raw.length!=8||start is! int||start<cue.end||duration is! int||duration!=cue.duration||sourceIn is! int||sourceIn<0||
      sourceEnd is! int||sourceEnd<=sourceIn||!speedOk(speedStart)||!speedOk(speedEnd)||
      lane!='new'||name is! String||name.trim().isEmpty||name.length>128||
      name.runes.any((v)=>v<32||(v>=127&&v<=159))){
     throw const FormatException('切り出し先または素材の範囲が安全に確認できません。');
   }
   return Map<String,dynamic>.unmodifiable(raw);
 }
}

class _HighlightBatch911 {
 const _HighlightBatch911(this.tick,this.ids,this.plan,{this.captionReceipt,this.captionStyle});
 final int tick;
 final List<String> ids;
 final Json plan;
 final Json? captionReceipt;
 final SubtitleStyle827? captionStyle;

 static _HighlightBatch911 withCaptions(int tick,List<String> ids,Json raw,
     List<HighlightCue909> cues,SubtitleStyle827 style){
   const invalid=FormatException('確認用テロップの内容・範囲・スタイルが不正です。');
   final digest=raw['digest'],lane=raw['caption_lane_name'],rows=raw['captions'];
   if(raw.length!=4||digest is! Map<String,dynamic>||lane is! String||lane.trim().isEmpty||
      lane.length>128||lane.runes.any((v)=>v<32||(v>=127&&v<=159))||
      raw['style']!=style.name||rows is! List||rows.length!=cues.length)throw invalid;
   final media=validate(digest,cues),clips=media['clips'] as List;
   final exact=<Json>[];
   for(var i=0;i<rows.length;i++){
     final row=rows[i],clip=clips[i] as Json;
     if(row is! Map<String,dynamic>||row.length!=6||row['cue_id']!=cues[i].id||
        row['start'] is! int||row['start']!=clip['start']||
        row['duration'] is! int||row['duration']!=clip['duration'])throw invalid;
     final text=row['text'],from=row['source_start'],to=row['source_end'];
     if(text is! String||text.trim().isEmpty||text.runes.length>512||utf8.encode(text).length>2048||
        from is! num||to is! num||!from.isFinite||!to.isFinite||from<0||to<=from||to>3600.1)throw invalid;
     exact.add(Map<String,dynamic>.unmodifiable(row));
   }
   return _HighlightBatch911(tick,ids,media,captionStyle:style,
     captionReceipt:Map<String,dynamic>.unmodifiable({...raw,'digest':media,
       'captions':List<Json>.unmodifiable(exact)}));
 }

 static Json validate(Json raw,List<HighlightCue909> cues){
   const invalid=FormatException('まとめの順番・範囲・切り出し先が安全に確認できません。');
   final start=raw['start'],duration=raw['duration'],lane=raw['lane'],name=raw['lane_name'],
     clips=raw['clips'];
   if(raw.length!=5||start is! int||cues.any((v)=>start<v.end)||
      duration is! int||duration<=0||lane!='new'||name is! String||name.trim().isEmpty||
      name.length>128||name.runes.any((v)=>v<32||(v>=127&&v<=159))||
      clips is! List||clips.length!=cues.length)throw invalid;
   bool speedOk(Object? v)=>v is num&&v.isFinite&&v>0;
   final exact=<Json>[];
   var position=start;
   for(var i=0;i<cues.length;i++){
     final row=clips[i],cue=cues[i];
     if(row is! Map<String,dynamic>||row.length!=7||row['cue_id']!=cue.id||
        row['start'] is! int||row['start']!=position||row['duration'] is! int||
        row['duration']!=cue.duration||row['source_in'] is! int||row['source_end'] is! int||
        (row['source_in'] as int)<0||(row['source_end'] as int)<=(row['source_in'] as int)||
        !speedOk(row['speed_start'])||!speedOk(row['speed_end']))throw invalid;
     exact.add(Map<String,dynamic>.unmodifiable(row));
     position+=cue.duration;
     if(position<start)throw invalid;
   }
   if(position-start!=duration)throw invalid;
   return Map<String,dynamic>.unmodifiable({...raw,'clips':List<Json>.unmodifiable(exact)});
 }
}

class _HighlightOpening913 {
 const _HighlightOpening913(this.bundle,this.intro,this.review,this.slot,this.discard);
 final Json bundle,intro;
 final _HighlightBatch911 review;
 final NarrationVoice901 slot;
 final Future<void> Function(Json) discard;

 static _HighlightOpening913 validate(Json bundle,String script,int tick,List<String> ids,
     List<HighlightCue909> cues,NarrationVoice901 slot,bool captions,SubtitleStyle827 style,
     Future<void> Function(Json) discard){
   const invalid=FormatException('ナレーションの時間または配置結果が不正です。');
   final key=bundle['key'],preview=bundle['preview'];
   if(key is! String||key.isEmpty||preview is! Map<String,dynamic>||preview.length!=3)throw invalid;
   final intro=preview['intro'],digest=preview['digest'],captionPlan=preview['captions'];
   if(intro is! Map<String,dynamic>||intro.length!=9||digest is! Map<String,dynamic>)throw invalid;
   final start=intro['start'],duration=intro['duration'],end=intro['end'],
     laneName=intro['lane_name'],provider=intro['provider'],sha=intro['source_sha256'];
   if(start is! int||cues.any((v)=>start<v.end)||duration is! int||duration<=0||
      end is! int||end<=start||end-start!=duration||digest['start']!=end||intro['lane']!='new'||
      laneName is! String||laneName.trim().isEmpty||laneName.length>128||intro['text']!=script||
      provider!=slot.voice.provider||intro['style_id'] is! int||intro['style_id']!=slot.voice.id||
      sha is! String||!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha))throw invalid;
   final _HighlightBatch911 review;
   if(captions){
     if(captionPlan is! Map<String,dynamic>||captionPlan.length!=3)throw invalid;
     review=_HighlightBatch911.withCaptions(tick,ids,{'digest':digest,...captionPlan},cues,style);
   }else{
     if(captionPlan!=null)throw invalid;
     review=_HighlightBatch911(tick,ids,_HighlightBatch911.validate(digest,cues));
   }
   // The producer's opaque identity is not reconstructed; the validated preview is display-only.
   return _HighlightOpening913(bundle,Map<String,dynamic>.unmodifiable(intro),review,slot,discard);
 }
}


class HighlightChat923 {
 const HighlightChat923(this.action,this.text);
 final String action,text;
 static HighlightChat923? parse(String value){
   final text=value.trim(),first=text.split('\n').first;
   if(!first.startsWith('見どころ')&&!first.startsWith('文字起こしから見どころ'))return null;
   if(RegExp(r'^見どころ案(?:を)?適用[。！]?$').hasMatch(first)&&text==first)return HighlightChat923('apply',text);
   if(RegExp(r'^見どころ案(?:を)?(?:破棄|取消)[。！]?$').hasMatch(first)&&text==first)return HighlightChat923('cancel',text);
   if(RegExp(r'候補|探|ダイジェスト|抜粋|切り出|マーカー|位置').hasMatch(first))return HighlightChat923('draft',text);
   return null;
 }
}

class TranscriptHighlightCard909 extends StatefulWidget {
 const TranscriptHighlightCard909({super.key,this.chatBuilder923});
 final Widget Function(TranscriptHighlightCardState909 state,Widget preview)? chatBuilder923;
 @override State<TranscriptHighlightCard909> createState()=>TranscriptHighlightCardState909();
}

class TranscriptHighlightCardState909 extends State<TranscriptHighlightCard909> {
 final _name=TextEditingController(),_openingScript=TextEditingController();
 _HighlightSource909? _source;
 List<HighlightCue909> _results=const [];
 int _used=0,_total=0,_selected=0;
 bool _working=false;
 String? _status;
 _HighlightExtract910? _extract;
 _HighlightBatch911? _batchReview;
 final _batchOrder=<int>[];
 bool _addCaptions=false,_addOpening=false,_draftingOpening=false,_addChapters=false,_addHeadings=false;
 SubtitleStyle827 _headingStyle=SubtitleStyle827.white;
 final _chapterEdits=<String,String>{};
 List<Json>? _chapterReview;
 int _openingDraftEpoch=0;
 int? _openingSlot;
 _HighlightOpening913? _opening;
 SubtitleStyle827 _captionStyle=SubtitleStyle827.white;

 @override void dispose(){_dropOpening();_openingScript.dispose();_name.dispose();super.dispose();}

 void _releaseOpening(Future<void> Function(Json) discard,Json bundle){
   unawaited(Future<void>.sync(()=>discard(bundle)).catchError((Object _){}));
 }

 void _dropOpening({bool release=true}){
   final old=_opening;_opening=null;
   if(release&&old!=null)_releaseOpening(old.discard,old.bundle);
 }

 void _invalidateBatch(){
   _openingDraftEpoch++;
   _chapterReview=null;
   _batchReview=null;
   _dropOpening();
 }

 String _chapterTitle(HighlightCue909 cue)=>_chapterEdits[cue.id]??suggestedChapterTitle915(cue.text);

 bool get _chaptersValid=>(!_addChapters&&!_addHeadings)||_batchOrder.every((i)=>validChapterTitle915(_chapterTitle(_results[i])));

 List<Json>? _confirmedChapters(DockServices s,_HighlightBatch911 digest){
   if(!_addChapters&&!_addHeadings)return null;
   if(!_chaptersValid||digest.ids.length!=_batchOrder.length||
      (_addHeadings?(s.checkDigestHeadings916==null||
        (_addOpening?s.applyDigestNarrationHeadings916==null:s.applyHighlightHeadings916==null)):
        (s.checkDigestChapters915==null||
        (_addOpening&&s.applyDigestNarrationChapters915==null)||
        (!_addOpening&&_addCaptions&&s.applyHighlightCaptionBatchChapters915==null)))){
     throw const FormatException('チャプターの名前または配置を確認できません。');
   }
   final chapters=List<Json>.unmodifiable([
     for(final i in _batchOrder)Map<String,dynamic>.unmodifiable({
       'cue_id':_results[i].id,'title':_chapterTitle(_results[i]).trim(),
     }),
   ]);
   for(var i=0;i<chapters.length;i++){
     if(chapters[i]['cue_id']!=digest.ids[i])throw const FormatException('チャプターの並びが変わりました。');
   }
   if(_addHeadings){s.checkDigestHeadings916!(chapters,digest.plan,_addChapters);}
   else{s.checkDigestChapters915!(chapters,digest.plan);}
   return chapters;
 }

 bool get _openingScriptValid{
   final value=_openingScript.text.trim();
   return value.isNotEmpty&&value.runes.length<=240&&utf8.encode(value).length<=960&&
     !value.runes.any((v)=>(v<32&&v!=10&&v!=13)||(v>=127&&v<=159));
 }

 bool _openingValid(DockServices s,_HighlightOpening913 opening){
   final cast=s.speech?.cast??const <SpeechVoice?>[];
   return _addOpening&&_openingSlot==opening.slot.slot&&opening.slot.matches(cast)&&
     opening.review.tick==s.snapshot['tick']&&opening.intro['text']==_openingScript.text.trim()&&
     opening.review.captionStyle==(_addCaptions?_captionStyle:null);
 }


 bool _valid(DockServices s,_HighlightSource909 source,{bool allowAiBusy=false}){
   final n=selectedPlacements(s);
   return identical(source.ai,s.ai)&&source.generation==s.ai?.generation&&
     (allowAiBusy||s.ai?.busy!=true)&&s.writable&&!s.playing&&
     s.snapshot['revision']==source.revision&&s.raster?.controls.projectEpoch==source.epoch&&
     n.length==1&&n.single['id']==source.id&&s.transfers.editable(source.id);
 }

 bool get _nameValid{
   final raw=_name.text;
   return raw.trim().isNotEmpty&&utf8.encode(raw).length<=512&&
       !raw.runes.any((v)=>v<32||(v>=127&&v<=159));
 }

 void _clear(){_invalidateBatch();_batchOrder.clear();_chapterEdits.clear();_addChapters=false;_addHeadings=false;_headingStyle=SubtitleStyle827.white;_addOpening=false;_openingSlot=null;_openingScript.clear();_addCaptions=false;_captionStyle=SubtitleStyle827.white;_extract=null;_source=null;_results=const [];_used=0;_total=0;_selected=0;_name.clear();}

 void _pick(int i){
   _extract=null;_selected=i;
   _name.text='見どころ ${i+1}';
 }

 Future<void> _propose(BuildContext context,_HighlightSource909 source)async{
   setState((){_working=true;_status=null;_clear();});
   try{
     final a=source.ai;
     if(!await a.batchModelPresent903()){
       if(!context.mounted||!_valid(DockServices.of(context),source))throw const ProductionCancelled();
       if(!await setupLlamaModel(context))return;
     }
     if(!context.mounted||!_valid(DockServices.of(context),source))throw const ProductionCancelled();
     final s=DockServices.of(context);
     final plan=s.transcriptHighlightPlan909!(source.id);
     final cues=parseHighlightCues909(plan['cues'],(s.project['tick_rate'] as int?)??1000);
     final total=plan['total'];
     if(total is! int||total<cues.length||total>6000)throw const FormatException('文字起こし候補数が不正です');
     if(!context.mounted||!_valid(DockServices.of(context),source))throw const ProductionCancelled();
     if(cues.isEmpty){
       setState((){_source=source;_used=0;_total=total;_status='提案できる時刻付きの原文がありません。';});
       return;
     }
     final original={for(final v in cues)v.id:v};
     var received=false;
     await a.planHighlights909(s.jobs,cues,(proposed){
       if(!context.mounted||!_valid(DockServices.of(context),source,allowAiBusy:true))throw const ProductionCancelled();
       if(received||proposed.length>3||proposed.map((v)=>v.id).toSet().length!=proposed.length||
          proposed.any((v)=>!original.containsKey(v.id)))throw const FormatException('AIの候補IDが不正です');
       received=true;
       final exact=List<HighlightCue909>.unmodifiable([for(final v in proposed)original[v.id]!]);
       setState((){
         _source=source;_results=exact;_used=cues.length;_total=total;
         if(exact.isNotEmpty){_pick(0);}
         else{_status='ローカルAIは見どころ候補を選びませんでした。';}
       });
     });
     if(context.mounted&&!received)setState((){_status=a.error.isEmpty?'見どころ候補は取得できませんでした。':a.error;});
   }on ProductionCancelled{
     if(context.mounted)setState(()=>_status='素材の選択や編集状態が変わったため、候補を取り消しました。');
   }catch(e){
     if(context.mounted)setState(()=>_status=e.toString());
   }finally{if(context.mounted)setState(()=>_working=false);}
 }

 void _reviewExtract(BuildContext context,_HighlightSource909 source,HighlightCue909 cue){
   try{
     final now=DockServices.of(context),tick=now.snapshot['tick'],
         preview=now.transcriptHighlightExtractPreview910;
     if(!_valid(now,source)||tick is! int||preview==null)throw const ProductionCancelled();
     final plan=_HighlightExtract910.validate(preview(source.id,cue.id),cue);
     setState((){_extract=_HighlightExtract910(cue.id,tick,plan);_status=null;});
   }on ProductionCancelled{
     setState((){_extract=null;_status='選択や編集状態が変わったため、切り出しを確認できませんでした。';});
   }catch(e){
     setState((){_extract=null;_status='切り出しを確認できませんでした：$e';});
   }
 }

 void _applyExtract(BuildContext context,_HighlightSource909 source,HighlightCue909 cue,
     _HighlightExtract910 review){
   try{
     final now=DockServices.of(context);
     if(!_valid(now,source)||now.snapshot['tick']!=review.tick||cue.id!=review.cueId||
        now.transcriptHighlightExtractPreview910==null)throw const ProductionCancelled();
     now.execute({'op':'apply_transcript_highlight_extract910',
       'id':source.id,'cue_id':cue.id,'expected_plan':review.plan,
       'expected_revision':source.revision,'expected_tick':review.tick});
     setState((){_clear();_status='見どころをタイムライン末尾の新規レーンに追加しました。元の素材と配置は変更していません。Undoで戻せます。';});
   }on ProductionCancelled{
     setState((){_extract=null;_status='選択・編集状態・再生ヘッドが変わりました。切り出しを再確認してください。';});
   }catch(e){
     setState((){_extract=null;_status='確認済みの計画を適用できませんでした。再確認してください：$e';});
   }
 }

 Future<void> _draftOpening914(BuildContext context,_HighlightSource909 source)async{
   final s=DockServices.of(context),generate=s.draftDigestNarration914,tick=s.snapshot['tick'];
   if(generate==null||!_valid(s,source)||_working||_draftingOpening||
      !_addOpening||_openingScript.text.isNotEmpty||_batchOrder.length<2||tick is! int)return;
   final epoch=_openingDraftEpoch;
   final ids=List<String>.unmodifiable(_batchOrder.map((i)=>_results[i].id));
   setState((){_draftingOpening=true;_status=null;});
   try{
     final result=(await generate(ids)).trim();
     await WidgetsBinding.instance.endOfFrame;
     if(!context.mounted)return;
     final now=DockServices.of(context);
     if(!_valid(now,source,allowAiBusy:true)||now.snapshot['tick']!=tick||
        !_addOpening||_openingDraftEpoch!=epoch||_openingScript.text.isNotEmpty||
        _batchOrder.length!=ids.length||
        List.generate(ids.length,(i)=>_results[_batchOrder[i]].id).asMap()
          .entries.any((e)=>e.value!=ids[e.key]))throw const ProductionCancelled();
     if(result.isEmpty||result.runes.length>240||utf8.encode(result).length>960||
        result.runes.any((v)=>(v<32&&v!=10&&v!=13)||(v>=127&&v<=159))){
       throw const FormatException('ナレーション案の長さまたは文字が不正です。');
     }
     setState((){
       _invalidateBatch();
       _openingScript.value=TextEditingValue(text:result,selection:TextSelection.collapsed(offset:result.length));
       _status='ローカルAIの下書きを入れました。内容を確認・編集してから、必要なら合成してください。';
     });
   }on ProductionCancelled{
     if(mounted)setState(()=>_status='確認中に選択や原稿が変わったため、AIの下書きは入れませんでした。');
   }catch(e){
     if(mounted)setState(()=>_status='ローカルAIの下書きを作成できませんでした：$e');
   }finally{
     if(mounted)setState(()=>_draftingOpening=false);
   }
 }

 Future<void> _prepareOpening913(BuildContext context,_HighlightSource909 source)async{
   Json? bundle;
   Future<void> Function(Json)? discard;
   try{
     final now=DockServices.of(context),tick=now.snapshot['tick'],slot=_openingSlot,
       prepare=now.prepareDigestNarration913,cast=now.speech?.cast??const <SpeechVoice?>[];
     discard=now.discardDigestNarration913;
     if(!_valid(now,source)||_working||_draftingOpening||!_addOpening||tick is! int||!_openingScriptValid||
        slot==null||slot<0||slot>=cast.length||cast[slot]==null||prepare==null||discard==null||
        now.applyDigestNarration913==null||_batchOrder.length<2)throw const ProductionCancelled();
     final voice=NarrationVoice901(slot,cast[slot]!);
     final cues=[for(final i in _batchOrder)_results[i]],script=_openingScript.text.trim(),
       captions=_addCaptions,style=_captionStyle;
     final ids=List<String>.unmodifiable(cues.map((v)=>v.id));
     setState((){_invalidateBatch();_working=true;_status='冒頭ナレーションを合成しています。タイムラインにはまだ追加しません。';});
     bundle=await prepare(source.id,ids,captions,style,script,voice,source.revision,tick);
     final ready=_HighlightOpening913.validate(bundle,script,tick,ids,cues,voice,captions,style,discard);
     await WidgetsBinding.instance.endOfFrame;
     if(!context.mounted||!_valid(DockServices.of(context),source)||
        !_openingValid(DockServices.of(context),ready))throw const ProductionCancelled();
     final chapters=_confirmedChapters(DockServices.of(context),ready.review);
     setState((){_opening=ready;_batchReview=ready.review;_chapterReview=chapters;_status=null;});
     bundle=null; // The dock retains the prepared bundle until approval or discard.
   }catch(e){
     if(mounted)setState(()=>_status='ナレーションの確認を完了できませんでした。タイムラインは変更していません：$e');
   }finally{
     if(bundle!=null&&discard!=null)_releaseOpening(discard,bundle);
     if(mounted&&_working)setState(()=>_working=false);
   }
 }

 void _reviewBatch(BuildContext context,_HighlightSource909 source){
   try{
     final now=DockServices.of(context),tick=now.snapshot['tick'],
       preview=now.transcriptHighlightBatchPreview911;
     if(!_valid(now,source)||tick is! int||preview==null||_batchOrder.length<2)throw const ProductionCancelled();
     final cues=[for(final i in _batchOrder)_results[i]];
     final ids=List<String>.unmodifiable(cues.map((v)=>v.id));
     final captions=now.transcriptHighlightCaptionBatchPreview912;
     if(_addCaptions&&(captions==null||now.applyHighlightCaptionBatch912==null))throw const ProductionCancelled();
     final review=_addCaptions?
       _HighlightBatch911.withCaptions(tick,ids,captions!(source.id,ids,_captionStyle),cues,_captionStyle):
       _HighlightBatch911(tick,ids,_HighlightBatch911.validate(preview(source.id,ids),cues));
     final chapters=_confirmedChapters(now,review);
     setState((){_batchReview=review;_chapterReview=chapters;_status=null;});
   }on ProductionCancelled{
     setState((){_batchReview=null;_status='選択や編集状態が変わりました。候補と切り出し先を再確認してください。';});
   }catch(e){
     setState((){_batchReview=null;_status='まとめの切り出し先を確認できませんでした：$e';});
   }
 }

 Future<void> _applyBatch(BuildContext context,_HighlightSource909 source,_HighlightBatch911 review)async{
   try{
     final now=DockServices.of(context),receipt=review.captionReceipt,style=review.captionStyle;
     if(!_valid(now,source)||now.snapshot['tick']!=review.tick||
        !identical(_batchReview,review)||now.transcriptHighlightBatchPreview911==null||
        _addCaptions!=(receipt!=null))throw const ProductionCancelled();
     final chapters=_chapterReview;
     if((_addChapters||_addHeadings)!=(chapters!=null))throw const ProductionCancelled();
     if(chapters!=null){
       final current=_confirmedChapters(now,review)!;
       if(jsonEncode(chapters)!=jsonEncode(current))throw const ProductionCancelled();
     }
     if(_addOpening){
       final opening=_opening,apply=now.applyDigestNarration913;
       if(opening==null||apply==null||!_openingValid(now,opening)||
          !identical(opening.review,review))throw const ProductionCancelled();
       setState((){_working=true;_status='確認済みのナレーションと見どころを配置しています。';});
       if(_addHeadings){
         await now.applyDigestNarrationHeadings916!(opening.bundle,_headingStyle,chapters!,_addChapters);
       }else if(chapters==null){await apply(opening.bundle);}
       else{await now.applyDigestNarrationChapters915!(opening.bundle,chapters);}
       if(mounted)setState((){_dropOpening(release:false);_clear();
         _status='冒頭ナレーションと見どころをまとめて追加しました。Undoで一括で戻せます。';});
     }else if(_addHeadings){
       setState((){_working=true;_status='確認済みの章見出しを作成しています。';});
       await now.applyHighlightHeadings916!(source.id,review.ids,review.plan,receipt,
         source.revision,review.tick,_headingStyle,chapters!,_addChapters);
       if(mounted)setState((){_clear();_status='見どころと章見出しを追加しました。Undoで一括で戻せます。';});
     }else if(receipt==null){
       now.execute({'op':'apply_transcript_highlight_batch911','id':source.id,'cue_ids':review.ids,
         'expected_plan':review.plan,'expected_revision':source.revision,'expected_tick':review.tick,
         if(chapters!=null)'chapter_titles':chapters});
       setState((){_clear();_status='見どころを選んだ順にタイムライン末尾の新規レーンにまとめました。Undoで一括で戻せます。';});
     }else{
       final apply=now.applyHighlightCaptionBatch912;
       if(apply==null||style==null||style!=_captionStyle)throw const ProductionCancelled();
       setState((){_working=true;_status='確認済みのテロップを作成しています。';});
       if(chapters==null){await apply(source.id,review.ids,receipt,source.revision,review.tick,style);}
       else{await now.applyHighlightCaptionBatchChapters915!(source.id,review.ids,receipt,source.revision,review.tick,style,chapters);}
       if(mounted)setState((){_clear();_status='見どころとテロップを追加しました。Undoで一括で戻せます。';});
     }
   }catch(e){
     if(mounted)setState((){_invalidateBatch();_status='まとめは追加されませんでした。確認時と状態が変わっていないか再確認してください：$e';});
   }finally{
     if(mounted&&_working)setState(()=>_working=false);
   }
 }

 void _toggleBatch(int index,bool value){
   _invalidateBatch();
   if(value){if(!_batchOrder.contains(index)&&_batchOrder.length<3)_batchOrder.add(index);}
   else{_batchOrder.remove(index);}
 }

 void _shiftBatch(int pos,int offset){
   final dest=pos+offset;
   if(dest<0||dest>=_batchOrder.length)return;
   _invalidateBatch();
   final value=_batchOrder.removeAt(pos);
   _batchOrder.insert(dest,value);
 }


 ({_HighlightSource909 source,String cue,String name,int tick})? _chatMarker923;
 bool get chatHighlightBusy923=>_working||_draftingOpening||_chatRunning923;
 bool _chatRunning923=false;
 Future<void> sendHighlight923(HighlightChat923 request)async{
   if(!mounted||chatHighlightBusy923)return;
   final ctx=context,s=DockServices.of(ctx);
   try{
     if(request.action=='cancel'){
       setState((){_chatMarker923=null;_clear();_status='見どころ案を破棄しました。';});return;
     }
     if(request.action=='apply'){
       final source=_source,marker=_chatMarker923,review=_batchReview,extract=_extract;
       if(source==null||!_valid(s,source))throw StateError('選択または編集履歴が変わりました。案を作り直してください。');
       if(marker!=null){
         if(!identical(marker.source,source)||s.snapshot['tick']!=marker.tick)throw StateError('再生位置が変わりました。');
         s.execute({'op':'apply_transcript_highlight_marker909','id':source.id,'cue_id':marker.cue,
           'name':marker.name,'expected_revision':source.revision,'expected_tick':marker.tick});
         setState((){_chatMarker923=null;_clear();_status='見どころマーカーを追加しました。Undoで戻せます。';});
       }else if(review!=null){
         await _applyBatch(ctx,source,review);
       }else if(extract!=null){
         _applyExtract(ctx,source,_results[_selected],extract);
       }else{throw StateError('タイムラインに適用する確認済みの案がありません。');}
       return;
     }
     final lines=request.text.split('\n'),first=lines.first;
     if(RegExp(r'自動適用|確認なし|元(?:の)?(?:素材|動画)を削除').hasMatch(first)){
       throw const FormatException('元素材は変更しません。差分を確認してから適用します。');
     }
     final options=first.split('「').first;
     final batch=options.contains('ダイジェスト');
     final extract=RegExp(r'抜粋|切り出').hasMatch(options);
     final marker=!batch&&options.contains('マーカー');
     final seek=options.contains('位置')&&options.contains('移動');
     final nums=RegExp(r'#([1-9][0-9]*)').allMatches(options).map((m)=>int.tryParse(m[1]!)).toList();
     setState((){_chatRunning923=true;_chatMarker923=null;_extract=null;_invalidateBatch();_status=null;});
     if(nums.isEmpty){
       final ai=s.ai,rows=selectedPlacements(s),rev=s.snapshot['revision'],tick=s.snapshot['tick'];
       if(ai==null||rev is! int||rows.length!=1||s.transcriptHighlightPlan909==null||!ai.batchLlamaAvailable903){
         throw StateError('編集できる動画・音声を1素材選び、ローカルAIを設定してください。');
       }
       final node=rows.single,id=node['id'],asset=placementAsset(s,node),legacy=asset?['legacy'],
         analysis=legacy is Map?legacy['MediaAnalysis']:null;
       if(id is! String||!['audio','video'].contains(asset?['kind'])||analysis is! Map||
         analysis['segments'] is! List||(analysis['segments'] as List).isEmpty){
         throw StateError('保存済み文字起こしのある動画・音声を選んでください。');
       }
       final source=_HighlightSource909(id,node['name']?.toString()??id,rev,s.raster?.controls.projectEpoch,ai,ai.generation);
       if(!_valid(s,source))throw StateError('編集対象を確認してください。');
       await _propose(ctx,source);
       if(!mounted)return;
       if(DockServices.of(ctx).snapshot['tick']!=tick){setState((){_clear();_status='再生位置が変わったため、案を取り消しました。';});return;}
     }
     if(!mounted)return;
     final now=DockServices.of(ctx),source=_source,tick=now.snapshot['tick'];
     if(source==null||_results.isEmpty||!_valid(now,source)||tick is! int){
       throw StateError(_status??'先に「見どころを探して」と入力し、番号を確認してください。');
     }
     if(!batch&&!extract&&!marker&&!seek)return;
     if(nums.toSet().length!=nums.length||nums.any((v)=>v==null||v>_results.length)){
       throw const FormatException('表示された異なる候補番号を指定してください。');
     }
     final order=nums.isEmpty?[for(var i=0;i<(batch?_results.length:1);i++)i]:nums.map((i)=>i!-1).toList();
     if((!batch&&order.length!=1)||(batch&&order.length<2))throw const FormatException('切り出しとマーカーは1件、ダイジェストは2～3件です。');
     if(seek){now.transport.seek(_results[order.single].start);setState(()=>_status='指定した見どころへ移動しました。');return;}
     if(extract&&!batch){setState(()=>_pick(order.single));_reviewExtract(ctx,source,_results[order.single]);return;}
     if(marker){
       final read=RegExp(r'「([^」]+)」').firstMatch(first);
       final name=read?[1]??'見どころ ${order.single+1}';
       if(utf8.encode(name).length>512||name.trim().isEmpty||name.runes.any((v)=>v<32||(v>=127&&v<=159))){
         throw const FormatException('マーカー名が不正です。');
       }
       setState(()=>_chatMarker923=(source:source,cue:_results[order.single].id,name:name.trim(),tick:tick));
       return;
     }
     final caption=RegExp(r'テロップ|字幕').hasMatch(options)&&!RegExp(r'(?:テロップ|字幕)(?:なし|不要)').hasMatch(options);
     final headings=RegExp(r'章見出し|画面見出し').hasMatch(options)&&!RegExp(r'(?:章見出し|画面見出し)(?:なし|不要)').hasMatch(options);
     final chapters=RegExp(r'チャプター|章マーカー').hasMatch(options)&&!RegExp(r'(?:チャプター|章マーカー)(?:なし|不要)').hasMatch(options);
     final opening=options.contains('ナレーション')&&!options.contains('ナレーションなし');
     var script=RegExp(r'ナレーション\s*[:：]\s*「([^」]+)」').firstMatch(first)?[1]??'';
     final titles=<String,String>{};
     final styleNames=const {'白':SubtitleStyle827.white,'ミント':SubtitleStyle827.mint,'琥珀':SubtitleStyle827.amber,
       '紙面':SubtitleStyle827.paper,'コーション':SubtitleStyle827.caution};
     var captionStyle=SubtitleStyle827.white,headingStyle=SubtitleStyle827.white;
     var slot=(now.speech?.cast??const <SpeechVoice?>[]).indexWhere((v)=>v!=null);
     for(final raw in lines.skip(1)){
       final line=raw.trim();
       if(line.isEmpty)continue;
       final title=RegExp(r'^章([1-3])\s*[:：]\s*「([^」]+)」$').firstMatch(line);
       if(title!=null){
         final i=int.parse(title[1]!)-1;
         if(i>=order.length||!validChapterTitle915(title[2]!)||(!chapters&&!headings)||titles.containsKey(_results[order[i]].id)){
           throw const FormatException('指定した章名を確認してください。');
         }
         titles[_results[order[i]].id]=title[2]!;continue;
       }
       final typed=RegExp(r'^(字幕スタイル|見出しスタイル|話者|ナレーション)\s*[:：]\s*(.+)$').firstMatch(line);
       if(typed==null)throw const FormatException('章名・ナレーション・話者・スタイルを指定してください。');
       final value=typed[2]!;
       switch(typed[1]){
         case '字幕スタイル': if(!caption||!styleNames.containsKey(value))throw const FormatException('字幕スタイルを確認してください。');captionStyle=styleNames[value]!;
         case '見出しスタイル': if(!headings||!styleNames.containsKey(value))throw const FormatException('見出しスタイルを確認してください。');headingStyle=styleNames[value]!;
         case '話者': slot=(int.tryParse(value)??0)-1;
         case 'ナレーション': final match=RegExp(r'^「([^」]+)」$').firstMatch(value);if(match==null)throw const FormatException('読み上げ原稿を「」で囲んでください。');script=match[1]!;
       }
     }
     setState((){
       _batchOrder..clear()..addAll(order);_chapterEdits..clear()..addAll(titles);
       _addCaptions=caption;_captionStyle=captionStyle;_addHeadings=headings;_headingStyle=headingStyle;_addChapters=chapters;
       _addOpening=opening;_openingSlot=slot<0?null:slot;_openingScript.text=script;
     });
     if(!opening){_reviewBatch(ctx,source);return;}
     if(script.isEmpty){
       await _draftOpening914(ctx,source);
       if(!mounted)return;
       if(_openingScript.text.isNotEmpty){
         setState(()=>_status='ローカルAIのナレーション下書き（未合成）：\n${_openingScript.text}\nこの原稿で進める場合は、見どころとオプションを指定し直し、次の行に ナレーション：「原稿」 を入力してください。');
       }else if(_status==null){setState(()=>_status='ナレーション原稿を「」で指定してください。');}
       return;
     }
     await _prepareOpening913(ctx,source);
   }catch(e){
     if(mounted)setState((){_chatMarker923=null;_extract=null;_invalidateBatch();_status='タイムラインは変更していません：$e';});
   }finally{if(mounted&&_chatRunning923)setState(()=>_chatRunning923=false);}
 }

 Widget _chatHighlightPreview923(BuildContext context){
   final s=DockServices.of(context),rate=(s.project['tick_rate'] as int?)??1000;
   String time(int t)=>(t/rate).toStringAsFixed(3)+' 秒';
   final marker=_chatMarker923,extract=_extract,review=_batchReview;
   if(_status==null&&_results.isEmpty&&!chatHighlightBusy923)return const SizedBox.shrink();
   return Card(key:const ValueKey('highlight-chat-923-preview'),child:Padding(padding:const EdgeInsets.all(8),child:
    Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(chatHighlightBusy923)const LinearProgressIndicator(),
      if(_status case final status?)SelectableText(status),
      for(final (i,cue) in _results.indexed)
        Text('#${i+1} ${time(cue.start)} ～ ${time(cue.end)}：${cue.text}'),
      if(marker!=null)Text(avsFormat822(context,'transcript.marker.pending',{'name':marker.name,'time':time(_results.singleWhere((v)=>v.id==marker.cue).start)})),
      if(extract!=null)Text(avsFormat822(context,'transcript.extract.pending',{'time':time(extract.plan['start'] as int),'duration':time(extract.plan['duration'] as int)})),
      if(review!=null)...[
        Text(avsFormat822(context,'transcript.review.pending',{'name':review.plan['lane_name'],'time':time(review.plan['start'] as int),'duration':time(review.plan['duration'] as int)})),
        for(final (i,row) in (review.plan['clips'] as List).indexed)
          Text('${i+1}. ${_results[_batchOrder[i]].text} → ${time(row['start'] as int)} ～ ${time((row['start'] as int)+(row['duration'] as int))}'),
        if(_addOpening)Text(avsFormat822(context,'transcript.opening',{'script':_openingScript.text})),
        for(final row in (review.captionReceipt?['captions'] as List?)??const [])
          Text(avsFormat822(context,'format.45930115976e0b5b',{'v1': (time(row['start'] as int)).toString(), 'v2': (row['text']).toString()})),
        for(final (i,row) in (_chapterReview??const <Json>[]).indexed)
          Text('${_addChapters?avsMessage822(context,'gui.29c7e3579bf21063'):''}${_addHeadings?avsMessage822(context,'gui.b9a3c5683ff59320'):''} ${time((review.plan['clips'] as List)[i]['start'] as int)}：${row['title']}'),
      ],
      if(marker!=null||extract!=null||review!=null)
         Text(avsMessage822(context,'gui.44f15492ad3e2fb5')),
    ])));
 }

 @override Widget build(BuildContext context){
   final chat=widget.chatBuilder923;
   if(chat!=null)return chat(this,_chatHighlightPreview923(context));
   final s=DockServices.of(context),a=s.ai,rows=selectedPlacements(s);
   if(a==null||s.transcriptHighlightPlan909==null)return const SizedBox.shrink();
   final n=rows.length==1?rows.single:null,id=n?['id'];
   final asset=n==null?null:placementAsset(s,n),legacy=asset?['legacy'];
   final analysis=legacy is Map?legacy['MediaAnalysis']:null;
   final saved=analysis is Map&&analysis['segments'] is List&&(analysis['segments'] as List).isNotEmpty;
   final media=id is String&&['audio','video'].contains(asset?['kind']);
   final rev=s.snapshot['revision'],epoch=s.raster?.controls.projectEpoch;
   final source=media&&rev is int?_HighlightSource909(id,n?['name']?.toString()??id,rev,epoch,a,a.generation):null;
   final allowed=source!=null&&saved&&a.batchLlamaAvailable903&&!_working&&_valid(s,source);
   final reviewed=_source;
   final valid=reviewed!=null&&!_working&&_valid(s,reviewed);
   final cast=s.speech?.cast??const <SpeechVoice?>[];
   final configured=[for(var i=0;i<cast.length;i++)if(cast[i]!=null)i];
   final openingUi=s.prepareDigestNarration913!=null&&s.discardDigestNarration913!=null&&s.applyDigestNarration913!=null;
   final chapterUi=s.checkDigestChapters915!=null&&
       (!_addOpening||s.applyDigestNarrationChapters915!=null)&&
       (_addOpening||!_addCaptions||s.applyHighlightCaptionBatchChapters915!=null);
   final headingUi=s.checkDigestHeadings916!=null&&
       (_addOpening?s.applyDigestNarrationHeadings916!=null:s.applyHighlightHeadings916!=null);
   final rate=(s.project['tick_rate'] as int?)??1000;
   String secs(int t)=>(t/(rate>0?rate:1000)).toStringAsFixed(3)+' 秒';
   return ExpansionTile(key:const ValueKey('transcript-highlights-909'),
     title: Text(avsMessage822(context,'gui.94138f9032d9de7c')),
     subtitle: Text(avsMessage822(context,'gui.c897ccf476b331e6')),
     children:[
        Text(avsMessage822(context,'gui.be080a04629536e7')),
       if(media&&!saved)TextButton(
         onPressed:s.openDock==null?null:()=>s.openDock!('映像・音声解析'),
         child: Text(avsMessage822(context,'gui.8bfd93d3444a261b'))),
       if(media&&saved&&!a.batchLlamaAvailable903) Text(avsMessage822(context,'gui.76149532a0507932')),
       TextButton(key:const ValueKey('highlights-909-propose'),
         onPressed:allowed?()=>_propose(context,source):null,child: Text(avsMessage822(context,'gui.39d19672ffb990f1'))),
       if(_working)const LinearProgressIndicator(),
       if(reviewed!=null)...[
         Text(avsFormat822(context,'format.340b311be8ec77b6',{'v1': (reviewed.name).toString(), 'v2': (_used).toString(), 'v3': (_total).toString()})),
         if(!valid&&!_working) Text(avsMessage822(context,'gui.114dba179be8ce40')),
         for(var i=0;i<_results.length;i++)
           ListTile(key:ValueKey('highlights-909-pick-$i'),selected:_selected==i,
             leading:Icon(_selected==i?Icons.radio_button_checked:Icons.radio_button_unchecked),
             title:Text(secs(_results[i].start)+' 〜 '+secs(_results[i].end)),
             subtitle:Text(avsMessage822(context,'gui.5c9a8a4039d65fea')+_results[i].text),
             onTap:valid?()=>setState(()=>_pick(i)):null),
         if(_results.isNotEmpty)...[
           TextButton(key:const ValueKey('highlights-909-seek'),
             onPressed:valid?(){
               final now=DockServices.of(context);
               if(_valid(now,reviewed))now.transport.seek(_results[_selected].start);
             }:null,child: Text(avsMessage822(context,'gui.786a8eda6a262c5c'))),
           TextField(key:const ValueKey('highlights-909-name'),controller:_name,enabled:valid,
             maxLength:512,decoration: InputDecoration(labelText:avsMessage822(context,'gui.563db3145b0cced6')),
             onChanged:(_)=>setState((){})),
           FilledButton(key:const ValueKey('highlights-909-apply'),
             onPressed:valid&&_nameValid?(){
               try{
                 final now=DockServices.of(context),tick=now.snapshot['tick'];
                 if(!_valid(now,reviewed)||tick is! int||!_nameValid)throw const ProductionCancelled();
                 now.execute({'op':'apply_transcript_highlight_marker909',
                   'id':reviewed.id,'cue_id':_results[_selected].id,'name':_name.text.trim(),
                   'expected_revision':reviewed.revision,'expected_tick':tick});
                 setState((){_clear();_status='選んだ原文の先頭にマーカーを追加しました。Undoで戻せます。';});
               }on ProductionCancelled{
                 setState(()=>_status='選択や編集状態が変わったため、適用しませんでした。');
               }catch(e){setState(()=>_status=e.toString());}
             }:null,child: Text(avsMessage822(context,'gui.59dc716001e13302'))),
           if(s.transcriptHighlightExtractPreview910!=null)...[
             const Divider(),
             TextButton(key:const ValueKey('highlights-910-extract-review'),
               onPressed:valid?()=>_reviewExtract(context,reviewed,_results[_selected]):null,
               child: Text(avsMessage822(context,'gui.6e7c557583bbfb2e'))),
             if(_extract case final review?)...[
               Text(avsFormat822(context,'format.20329351187a9236',{'v1': (secs(_results[_selected].start)).toString(), 'v2': (secs(_results[_selected].end)).toString()}),
                 key:const ValueKey('highlights-910-original')),
               Text(avsFormat822(context,'format.bc4886167bdc7d6f',{'v1': (secs(review.plan['source_in'] as int)).toString(), 'v2': (secs(review.plan['source_end'] as int)).toString()}),
                 key:const ValueKey('highlights-910-source')),
               Text(avsFormat822(context,'format.0f18d3a0363bae17',{'v1': (review.plan['lane_name']).toString(), 'v2': (secs(review.plan['start'] as int)).toString(), 'v3': (secs((review.plan['start'] as int) + (review.plan['duration'] as int))).toString()}),
                 key:const ValueKey('highlights-910-target')),
                Text(avsMessage822(context,'gui.b46786b7c1a8b8cb')),
               if(!valid||s.snapshot['tick']!=review.tick)
                  Text(avsMessage822(context,'gui.6bac26756220f86d')),
               FilledButton(key:const ValueKey('highlights-910-extract-apply'),
                 onPressed:valid&&s.snapshot['tick']==review.tick?
                   ()=>_applyExtract(context,reviewed,_results[_selected],review):null,
                 child: Text(avsMessage822(context,'gui.81438efd5de110c4'))),
             ],
           ],
           if(_results.length>=2&&s.transcriptHighlightBatchPreview911!=null)...[
             const Divider(),
             ExpansionTile(key:const ValueKey('highlights-911-batch'),
               title: Text(avsMessage822(context,'gui.804a8862c3dd9011')),
               subtitle: Text(avsMessage822(context,'gui.8ae25d8b113e9b2e')),
               children:[
                  Text(avsMessage822(context,'gui.3c622a0590909d31')),
                 for(var i=0;i<_results.length;i++)
                   CheckboxListTile(key:ValueKey('highlights-911-choose-$i'),
                     title:Text(_results[i].text),subtitle:Text(avsFormat822(context,'format.20329351187a9236',{'v1': (secs(_results[i].start)).toString(), 'v2': (secs(_results[i].end)).toString()})),
                     value:_batchOrder.contains(i),
                     onChanged:valid?((v)=>setState(()=>_toggleBatch(i,v==true))):null),
                 for(var j=0;j<_batchOrder.length;j++)
                   ListTile(key:ValueKey('highlights-911-order-$j'),
                     title:Text('${j+1}. ${_results[_batchOrder[j]].text}'),
                     trailing:Row(mainAxisSize:MainAxisSize.min,children:[
                       IconButton(key:ValueKey('highlights-911-up-$j'),tooltip:avsMessage822(context,'gui.9686a00343809616'),icon:const Icon(Icons.arrow_upward),
                         onPressed:valid&&j>0?()=>setState(()=>_shiftBatch(j,-1)):null),
                       IconButton(key:ValueKey('highlights-911-down-$j'),tooltip:avsMessage822(context,'gui.2a42fdd4259db0a3'),icon:const Icon(Icons.arrow_downward),
                         onPressed:valid&&j<_batchOrder.length-1?()=>setState(()=>_shiftBatch(j,1)):null),
                     ])),
                 if(s.transcriptHighlightCaptionBatchPreview912!=null&&s.applyHighlightCaptionBatch912!=null)...[
                   SwitchListTile(key:const ValueKey('highlights-912-caption-option'),value:_addCaptions,
                     title: Text(avsMessage822(context,'gui.f16d911784e4ab34')),
                     subtitle: Text(avsMessage822(context,'gui.38707dd1cb7fd189')),
                     onChanged:valid?(value)=>setState((){_addCaptions=value;_invalidateBatch();}):null),
                   if(_addCaptions)DropdownButton<SubtitleStyle827>(
                     key:const ValueKey('highlights-912-caption-style'),value:_captionStyle,
                     items:[for(final v in SubtitleStyle827.values)DropdownMenuItem(value:v,child:Text(v.label))],
                     onChanged:valid?(v){if(v!=null&&v!=_captionStyle)setState((){_captionStyle=v;_invalidateBatch();});}:null),
                 ],
                 if(openingUi)...[
                   SwitchListTile(key:const ValueKey('highlights-913-opening-option'),value:_addOpening,
                     title: Text(avsMessage822(context,'gui.7efcaf83907eb14b')),
                     subtitle: Text(avsMessage822(context,'gui.b103e9cbe95c56d8')),
                     onChanged:valid?(v)=>setState((){_addOpening=v;_invalidateBatch();}):null),
                   if(_addOpening)...[
                     TextField(key:const ValueKey('highlights-913-opening-script'),controller:_openingScript,
                       enabled:!_working&&_valid(s,reviewed,allowAiBusy:_draftingOpening),
                       maxLength:240,minLines:2,maxLines:4,
                       decoration: InputDecoration(labelText:avsMessage822(context,'gui.8a8ba7314b7f8493')),
                       onChanged:(_)=>setState(_invalidateBatch)),
                     if(s.draftDigestNarration914!=null)...[
                       TextButton(key:const ValueKey('highlights-914-opening-draft'),
                         onPressed:valid&&!_draftingOpening&&_openingScript.text.isEmpty&&_batchOrder.length>=2?
                           ()=>_draftOpening914(context,reviewed):null,
                         child: Text(avsMessage822(context,'gui.9144435460df2459'))),
                        Text(avsMessage822(context,'gui.f460733df9113202')),
                       if(_draftingOpening) Text(avsMessage822(context,'gui.8bbc72c628b9a3d2')),
                       if(!_draftingOpening&&_openingScript.text.isNotEmpty)
                          Text(avsMessage822(context,'gui.f8198721f658a039')),
                     ],
                     if(configured.isEmpty) Text(avsMessage822(context,'gui.682ed5623e4f80d5')),
                     if(configured.isNotEmpty)DropdownButton<int>(key:const ValueKey('highlights-913-opening-voice'),
                       value:configured.contains(_openingSlot)?_openingSlot:null,hint: Text(avsMessage822(context,'gui.e428e1f080c26560')),
                       items:[for(final i in configured)DropdownMenuItem(value:i,child:Text('${i+1}. ${cast[i]!.name}'))],
                       onChanged:valid?(slot)=>setState((){_openingSlot=slot;_invalidateBatch();}):null),
                   ],
                 ],
                 if(chapterUi)...[
                   SwitchListTile(key:const ValueKey('highlights-915-chapters'),value:_addChapters,
                     title: Text(avsMessage822(context,'gui.86c0b70f911df64b')),
                     subtitle: Text(avsMessage822(context,'gui.fa6a661a33c01ff7')),
                     onChanged:valid?(v)=>setState((){_addChapters=v;_invalidateBatch();}):null),
                   if(_addChapters) Text(avsMessage822(context,'gui.da8fc7b27e4149ae')),
                 ],
                 if(headingUi)...[
                   SwitchListTile(key:const ValueKey('highlights-916-headings'),value:_addHeadings,
                     title: Text(avsMessage822(context,'gui.a8051e8844226dc7')),
                     subtitle: Text(avsMessage822(context,'gui.ac745fa95239481e')),
                     onChanged:valid?(v)=>setState((){_addHeadings=v;_invalidateBatch();}):null),
                   if(_addHeadings) Text(avsMessage822(context,'gui.c2c9573858e3988b')),
                   if(_addHeadings)DropdownButton<SubtitleStyle827>(
                     key:const ValueKey('highlights-916-heading-style'),value:_headingStyle,
                     items:[for(final v in SubtitleStyle827.values)DropdownMenuItem(value:v,child:Text(v.label))],
                     onChanged:valid?(v){if(v!=null&&v!=_headingStyle)setState((){_headingStyle=v;_invalidateBatch();});}:null),
                 ],
                 if(_addChapters||_addHeadings)...[
                     for(final i in _batchOrder)TextFormField(
                       key:ValueKey('highlights-915-title-${_results[i].id}'),
                       initialValue:_chapterTitle(_results[i]),enabled:valid,maxLength:120,
                       decoration:InputDecoration(labelText:avsFormat822(context,'format.bd1bd8021dd71f5a',{'v1': (_batchOrder.indexOf(i) + 1).toString()}),
                         errorText:validChapterTitle915(_chapterTitle(_results[i]))?null:avsMessage822(context,'gui.5eb8f6c16ce64456')),
                       onChanged:(value)=>setState((){_chapterEdits[_results[i].id]=value;_invalidateBatch();})),
                 ],
                 if(!_addOpening)TextButton(key:const ValueKey('highlights-911-review'),
                   onPressed:valid&&_batchOrder.length>=2&&_chaptersValid&&(!_addChapters||chapterUi)&&(!_addHeadings||headingUi)?()=>_reviewBatch(context,reviewed):null,
                   child: Text(avsMessage822(context,'gui.b4a2f9027d12c9fc'))),
                 if(_addOpening)TextButton(key:const ValueKey('highlights-913-opening-prepare'),
                   onPressed:valid&&!_draftingOpening&&_batchOrder.length>=2&&configured.contains(_openingSlot)&&_openingScriptValid&&_chaptersValid&&(!_addChapters||chapterUi)&&(!_addHeadings||headingUi)?
                     ()=>_prepareOpening913(context,reviewed):null,
                   child: Text(avsMessage822(context,'gui.25496721e789288e'))),
                 if(_opening case final opening?)...[
                   Text(avsFormat822(context,'format.b5110e8a182df8b8',{'v1': (secs(opening.intro['duration'] as int)).toString(), 'v2': (opening.intro['lane_name']).toString(), 'v3': (secs(opening.intro['start'] as int)).toString(), 'v4': (secs(opening.intro['end'] as int)).toString()}),
                     key:const ValueKey('highlights-913-opening-duration')),
                   Text(avsFormat822(context,'format.2374c0e7840ca2ff',{'v1': (opening.slot.voice.name).toString(), 'v2': (opening.intro['text']).toString()})),
                    Text(avsMessage822(context,'gui.14eecc8b672ad58e')),
                   TextButton(key:const ValueKey('highlights-913-opening-discard'),onPressed:_working?null:
                     ()=>setState((){_invalidateBatch();_status='生成済みナレーションを破棄しました。タイムラインは変更していません。';}),
                     child: Text(avsMessage822(context,'gui.62107b0c0d3fa7f1'))),
                 ],
                 if(_batchReview case final review?)...[
                   Text(avsFormat822(context,'format.53a14a4fc7ceb85c',{'v1': (review.plan['lane_name']).toString(), 'v2': (secs(review.plan['start'] as int)).toString(), 'v3': (secs(review.plan['duration'] as int)).toString()}),
                     key:const ValueKey('highlights-911-total')),
                   for(var j=0;j<_batchOrder.length;j++)Builder(builder:(_){
                     final clip=(review.plan['clips'] as List)[j] as Json,cue=_results[_batchOrder[j]];
                     final start=clip['start'] as int;
                     return ListTile(key:ValueKey('highlights-911-target-$j'),
                       title:Text('${j+1}. ${cue.text}'),
                       subtitle:Text(avsFormat822(context,'format.bb793b5f150ed164',{'v1': (secs(cue.start)).toString(), 'v2': (secs(cue.end)).toString(), 'v3': (secs(start)).toString(), 'v4': (secs(start+cue.duration)).toString(), 'v5': (secs(clip["source_in"] as int)).toString(), 'v6': (secs(clip["source_end"] as int)).toString()})));
                   }),
                   if(review.captionReceipt case final receipt?)...[
                     Text(avsFormat822(context,'format.44466eb7f8a9e5e1',{'v1': ((receipt['captions'] as List).length).toString(), 'v2': (receipt['caption_lane_name']).toString(), 'v3': (review.captionStyle?.label).toString()}),
                       key:const ValueKey('highlights-912-caption-count')),
                     for(final (j,row) in (receipt['captions'] as List<Json>).indexed)
                       ListTile(key:ValueKey('highlights-912-caption-$j'),
                         title:Text(row['text'] as String),
                         subtitle:Text(avsFormat822(context,'format.26603817715034b3',{'v1': (secs(row['start'] as int)).toString(), 'v2': (secs((row['start'] as int) + (row['duration'] as int))).toString()}))),
                   ],
                   if(_chapterReview case final chapterRows?)...[
                     if(_addChapters)...[
                        Text(avsMessage822(context,'gui.bc5eec67552f2542')),
                       for(final (j,chapter) in chapterRows.indexed)
                         Text('${secs(((review.plan['clips'] as List)[j] as Json)['start'] as int)}：${chapter['title']}',
                           key:ValueKey('highlights-915-review-$j')),
                     ],
                     if(_addHeadings)...[
                       Text(avsFormat822(context,'format.44d71888beaded99',{'v1': (_headingStyle.label).toString()})),
                       for(final (j,chapter) in chapterRows.indexed)Builder(builder:(_){
                         final range=(review.plan['clips'] as List)[j] as Json,start=range['start'] as int,
                           duration=range['duration'] as int,cap=(rate>0?rate:1000)*2;
                         return Text('${secs(start)} ～ ${secs(start+(duration<cap?duration:cap))}：${chapter['title']}',
                           key:ValueKey('highlights-916-review-$j'));
                       }),
                     ],
                   ],
                    Text(avsMessage822(context,'gui.a1990722500c83ab')),
                   if(!valid||s.snapshot['tick']!=review.tick||(_addOpening&&(_opening==null||!_openingValid(s,_opening!))))
                      Text(avsMessage822(context,'gui.6bac26756220f86d')),
                   FilledButton(key:const ValueKey('highlights-911-apply'),
                     onPressed:valid&&s.snapshot['tick']==review.tick&&(!_addChapters||chapterUi)&&(!_addHeadings||headingUi)&&
                       (!_addOpening||(_opening!=null&&_openingValid(s,_opening!)))?
                       ()=>_applyBatch(context,reviewed,review):null,
                     child:Text(_addHeadings?avsMessage822(context,'gui.8cb5a23010534442'):_addOpening?avsMessage822(context,'gui.636c2e14e7238d87'):review.captionReceipt==null?avsMessage822(context,'gui.7b360cfc76c5ac37'):avsMessage822(context,'gui.efc14215c49e51f4'))),
                 ],
               ]),
           ],
         ],
         TextButton(onPressed:_working?null:()=>setState((){_clear();_status=null;}),
           child: Text(avsMessage822(context,'gui.0c62d86d38655617'))),
       ],
       if(_status case final text?)Text(text,key:const ValueKey('highlights-909-status')),
     ]);
 }
}
