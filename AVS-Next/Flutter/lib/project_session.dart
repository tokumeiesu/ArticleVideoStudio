import 'core.dart';
import 'digest_export_range917.dart';
import 'digest_isolation918.dart';
import 'digest_sidecar919.dart';
import 'digest_multi_captions921.dart';
import 'digest_caption_publish912.dart' show sameDigestReceipt912;
import 'project_focus.dart';

/// One session for the whole workspace shell, never one per dock or preset.
/// Detached rendering/codec workers are not editing sessions.
class ProjectSession {
  ProjectSession(this._invoke, this._release);
  factory ProjectSession.native() {
    final engine=Core();
    return ProjectSession(engine.call,engine.close);
  }
  // Core replies are JSON trees. Recursively detach and freeze once per
  // successful dispatch, not once per consuming dock.
  static Object? _freeze(Object? value){
    if(value is Map)return Map<String,dynamic>.unmodifiable({for(final e in value.entries)e.key as String:_freeze(e.value)});
    if(value is List)return List<dynamic>.unmodifiable(value.map(_freeze));
    return value;
  }
  final Json Function(Json) _invoke;
  final void Function() _release;
  Json _state={};
  late final ProjectFocus focus=ProjectFocus(node);
  bool _closed=false;
  // A revision identifies an edit; the epoch identifies the open document.
  int _projectEpoch454=0;
  int get projectEpoch454=>_projectEpoch454;
  int _selectionEpoch914=0;
  int get selectionEpoch914=>_selectionEpoch914;
  String? _selectedAssetId;
  String? get selectedAssetId=>_selectedAssetId;
  void selectAsset(String? id){if(_closed)throw StateError('Project session closed');_selectedAssetId=list('assets').any((a)=>a['id']==id)?id:null;}
  bool get writable=>!_closed&&project['read_only']!=true;
  Json get state=>_state;
  Json get project=>(_state['project'] as Json?)??{};
  List<Json> list(String key)=>((project[key] as List?)??[]).cast<Json>();
  List<String> get selection=>((_state['selection'] as List?)??[]).cast<String>();
  int? get revision=>_state['revision'] as int?;
  Map<String,Json> _nodes={};
  Json? node(String? id)=>_nodes[id];
  void _indexNodes(){_nodes={for(final n in list('nodes'))n['id'] as String:n};}
  /// Native read-only viewport geometry query; never publishes a new project
  /// snapshot, changes the selection, or restarts the transport.
  List<Json> deckPlan560(int tick){if(_closed)throw StateError('Project session closed');return (_invoke({'op':'deck_static_at566','tick':tick})['composite_preview'] as List).cast<Json>();}
  // Read-only query: unlike the edit gateway this never pauses shared playback.
  Json transcriptHighlightIntroPreview913(String id,List<String> cues,Json narration,String? style){
    if(_closed||revision==null||selection.length!=1||selection.single!=id||
      cues.length<2||cues.length>3||cues.toSet().length!=cues.length||cues.any((cue)=>cue.isEmpty||cue.length>128)){
      throw StateError('1素材から重複のない見どころを2～3件選んでください');
    }
    final rev=revision,tick=state['tick'],ordered=List<String>.unmodifiable(cues);
    final reply=_invoke({'op':'preview_transcript_highlight_intro913','id':id,
      'cue_ids':ordered,'caption_style':style,'narration':narration,'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||selection.length!=1||selection.single!=id||
      reply.length!=3||reply['intro'] is! Map||reply['digest'] is! Map||!reply.containsKey('captions')||
      (style==null?reply['captions']!=null:reply['captions'] is! Map||reply['captions']['style']!=style)){
      throw StateError('導入ナレーションの配置案が不正です');
    }
    return _freeze(reply) as Json;
  }
  Json transcriptHighlightCaptionBatchPreview912(String id,List<String> cues,String style){
    if(_closed||revision==null||selection.length!=1||selection.single!=id||
      cues.isEmpty||cues.length>3||cues.toSet().length!=cues.length||cues.any((cue)=>cue.isEmpty||cue.length>128)){
      throw StateError('1素材から重複のない見どころを3件まで選んでください');
    }
    final rev=revision,tick=state['tick'],ordered=List<String>.unmodifiable(cues);
    final reply=_invoke({'op':'preview_transcript_highlight_caption_batch912','id':id,
      'cue_ids':ordered,'style':style,'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||selection.length!=1||selection.single!=id||
      reply.length!=4||reply['style']!=style||reply['caption_lane_name'] is! String||
      reply['digest'] is! Map||reply['captions'] is! List||(reply['captions'] as List).length!=ordered.length){
      throw StateError('ダイジェストとテロップの配置案が不正です');
    }
    return _freeze(reply) as Json;
  }
  Json transcriptHighlightBatchPreview911(String id,List<String> cues){
    if(_closed||revision==null||selection.length!=1||selection.single!=id||
      cues.isEmpty||cues.length>3||cues.toSet().length!=cues.length||cues.any((cue)=>cue.isEmpty||cue.length>128)){
      throw StateError('1素材から重複のない見どころを3件まで選んでください');
    }
    final rev=revision,tick=state['tick'],ordered=List<String>.unmodifiable(cues);
    final reply=_invoke({'op':'preview_transcript_highlight_batch911','id':id,'cue_ids':ordered,
      'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||selection.length!=1||selection.single!=id||
      reply['start'] is! int||reply['duration'] is! int||reply['lane']!='new'||reply['lane_name'] is! String||
      reply['clips'] is! List||(reply['clips'] as List).length!=ordered.length){
      throw StateError('ダイジェストの配置案が不正です');
    }
    return _freeze(reply) as Json;
  }
  Json transcriptHighlightExtractPreview910(String id,String cue){
    if(_closed||revision==null||selection.length!=1||selection.single!=id)throw StateError('見どころの素材を1つ選んでください');
    final rev=revision,tick=state['tick'];
    final reply=_invoke({'op':'preview_transcript_highlight_extract910','id':id,'cue_id':cue,
      'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||selection.length!=1||selection.single!=id||
      reply['start'] is! int||reply['duration'] is! int||reply['source_in'] is! int||reply['source_end'] is! int||
      reply['speed_start'] is! num||reply['speed_end'] is! num||reply['lane']!='new'||reply['lane_name'] is! String){
      throw StateError('抜粋の配置案が不正です');
    }
    return _freeze(reply) as Json;
  }
  Json prepareDigestSidecars919(Json expected){
    if(_closed||revision==null||selection.isEmpty||selection.length>4){
      throw StateError('書き出すダイジェストを選んでください。');
    }
    final rev=revision,tick=state['tick'],epoch=_selectionEpoch914,projectEpoch=_projectEpoch454;
    final snapshot=_state,picked=selection.first;
    final reply=_invoke({'op':'prepare_digest_sidecars919','id':picked,
      'expected_revision':rev,'expected_tick':tick});
    if(!identical(_state,snapshot)||revision!=rev||state['tick']!=tick||
       _selectionEpoch914!=epoch||_projectEpoch454!=projectEpoch){
      throw StateError('確認した字幕・チャプターの対象が変わりました。');
    }
    parseDigestSidecars919(reply,expected);
    return _freeze(reply) as Json;
  }
  DigestIsolation918 prepareDigestExport918(Json expected){
    if(_closed||revision==null||selection.isEmpty||selection.length>4){
      throw StateError('書き出すダイジェストを選んでください。');
    }
    final rev=revision,tick=state['tick'],epoch=_selectionEpoch914,projectEpoch=_projectEpoch454;
    final snapshot=_state,picked=selection.first;
    final reply=_invoke({'op':'prepare_digest_export918','id':picked,
      'expected_revision':rev,'expected_tick':tick});
    if(!identical(_state,snapshot)||revision!=rev||state['tick']!=tick||
       _selectionEpoch914!=epoch||_projectEpoch454!=projectEpoch){
      throw StateError('対象の選択かプロジェクトが変更されました。');
    }
    return parseDigestIsolation918(_freeze(reply) as Json,expected);
  }
  Json? planDigestExport917(){
    if(_closed||revision==null||selection.isEmpty||selection.length>4)return null;
    final picked=selection.first,current=node(picked),legacy=current?['legacy'];
    if(legacy is! Map||legacy['digest_export917'] is! Map)return null;
    final rev=revision,tick=state['tick'],epoch=_selectionEpoch914;
    final reply=_invoke({'op':'plan_digest_export917','id':picked,
      'expected_revision':rev,'expected_tick':tick});
    final raw=reply['digest_export917']??reply;
    if(revision!=rev||state['tick']!=tick||_selectionEpoch914!=epoch||raw is! Map<String,dynamic>){
      throw StateError('対象の選択または範囲が変わりました。');
    }
    DigestExportRange917.parse(raw);
    final members=raw['members'],intro=raw['intro'];
    if(members is! List||members.isEmpty||members.length>3||
       selection.any((v)=>v!=intro&&!members.contains(v))){
      throw StateError('同じダイジェストの抜粋または冒頭ナレーションだけを選んでください。');
    }
    return _freeze(raw) as Json;
  }
  bool _multiSelection920(Iterable<String> ids){
    final selected=selection,exact=ids.toSet();
    return !_closed&&revision!=null&&selected.length>=2&&selected.length<=3&&
      exact.length==selected.length&&selected.every(exact.contains);
  }
  Json planMultiDigestCues920(List<String> ids){
    final selected=List<String>.unmodifiable(ids),rev=revision,tick=state['tick'],snapshot=_state;
    if(!_multiSelection920(selected)||ids.length!=selection.length){
      throw StateError('文字起こし済みの映像・音声クリップを2〜3件選んでください。');
    }
    final reply=_invoke({'op':'plan_multi_digest_cues920','ids':selected,
      'expected_revision':rev,'expected_tick':tick});
    final sources=reply['sources'];
    if(!identical(snapshot,_state)||reply.length!=1||sources is! List||sources.length!=ids.length){
      throw StateError('複数素材の見どころを確認できません。');
    }
    for(var i=0;i<selected.length;i++){
      final row=sources[i];
      if(row is! Map||row['id']!=selected[i]||row['name'] is! String||row['cues'] is! List||
         row['total'] is! int||row['total']<=0||row['total']>12){
        throw const FormatException('対象素材または候補一覧が不正です。');
      }
    }
    return _freeze(reply) as Json;
  }
  Json previewMultiDigest920(List<Json> items){
    final ids=<String>[],keys=<String,Set<String>>{};
    if(items.length<2||items.length>3)throw const FormatException('抜粋を2〜3件選んでください。');
    for(final item in items){
      final id=item['id'],cue=item['cue_id'];
      if(item.length!=2||id is! String||id.isEmpty||id.length>128||cue is! String||
         cue.isEmpty||cue.length>128||!keys.putIfAbsent(id,()=> <String>{}).add(cue)){
        throw const FormatException('同じ候補の重複、または不正な候補です。');
      }
      ids.add(id);
    }
    if(!_multiSelection920(ids))throw StateError('選択したすべての素材から候補を1つ以上選んでください。');
    final ordered=_freeze(items) as List,snapshot=_state,rev=revision,tick=state['tick'];
    final reply=_invoke({'op':'preview_multi_digest920','items':ordered,
      'expected_revision':rev,'expected_tick':tick});
    final start=reply['start'],end=reply['end'],duration=reply['duration'],clips=reply['clips'];
    if(!identical(snapshot,_state)||reply.length!=6||reply['lane']!='new'||reply['lane_name'] is! String||
       start is! int||end is! int||duration is! int||start<0||duration<=0||end-start!=duration||
       clips is! List||clips.length!=items.length){
      throw StateError('複数素材の配置範囲を確認できません。');
    }
    var at=start;
    for(var i=0;i<clips.length;i++){
      final row=clips[i];
      if(row is! Map||row['id']!=ids[i]||row['cue_id']!=items[i]['cue_id']||row['start']!=at||
         row['duration'] is! int||row['duration']<=0||row['source_in'] is! int||row['source_end'] is! int||
         row['source_end']<=row['source_in']){
        throw StateError('指定の素材・抜粋順・元ファイル範囲と配置案が一致しません。');
      }
      at+=row['duration'] as int;
    }
    if(at!=end)throw StateError('配置案の区間が連続していません。');
    return _freeze(reply) as Json;
  }
  Json previewMultiDigestCaptions921(List<Json> items,String style){
    final digest=previewMultiDigest920(items),snapshot=_state,rev=revision,at=state['tick'];
    final ordered=_freeze(items) as List;
    final reply=_invoke({'op':'preview_multi_digest_captions921','items':ordered,'style':style,
      'expected_revision':rev,'expected_tick':at});
    if(!identical(snapshot,_state)||revision!=rev||state['tick']!=at){
      throw StateError('素材の選択、編集状態、または再生位置が変わりました。');
    }
    multiDigestCaptionTexts921(reply,digest,items,style);
    return _freeze(reply) as Json;
  }
  Json previewMultiDigestChapters922(List<Json> items,List<Json> titles,String? style){
    final digest=previewMultiDigest920(items),snapshot=_state,rev=revision,at=state['tick'];
    final reply=_invoke({'op':'preview_multi_digest_chapters922','items':_freeze(items),'chapter_titles':_freeze(titles),
      'style':style,'expected_revision':rev,'expected_tick':at});
    if(!identical(snapshot,_state)||revision!=rev||state['tick']!=at||
        reply.length!=3||!sameDigestReceipt912(reply['digest'],digest)){
      throw StateError('素材の配置を確認できません。もう一度お試しください。');
    }
    final chapters=reply['chapters'],clips=digest['clips'],captions=reply['captions'];
    if(chapters is! List||clips is! List||chapters.length!=items.length||
        clips.length!=items.length||titles.length!=items.length||
        (style==null ? captions!=null : captions is! Json)){
      throw const FormatException('章マーカーの配置が不正です。');
    }
    for(var i=0;i<items.length;i++){
      final row=chapters[i],clip=clips[i],item=items[i],title=titles[i]['title'];
      if(row is! Map||row.length!=4||clip is! Map||title is! String||
        row['id']!=item['id']||row['cue_id']!=item['cue_id']||
        row['tick'] is! int||row['tick']!=clip['start']||row['title']!=title.trim()){
        throw const FormatException('章マーカーと抜粋の対応を確認できません。');
      }
    }
    if(style!=null){multiDigestCaptionTexts921(captions as Json,digest,items,style);}
    return _freeze(reply) as Json;
  }
  Json transcriptHighlightPlan909(String id){
    if(_closed||revision==null||selection.length!=1||selection.single!=id)throw StateError('文字起こしのある素材を1つ選んでください');
    final rev=revision,tick=state['tick'];
    final reply=_invoke({'op':'plan_transcript_highlights909','id':id,'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||reply['cues'] is! List||reply['total'] is! int)throw StateError('見どころ候補の解析結果が不正です');
    return _freeze(reply) as Json;
  }
  Json planInnerSilence906(String id){
    if(_closed||revision==null||selection.length!=1||selection.single!=id)throw StateError('解析対象を1つ選んでください');
    final rev=revision,tick=state['tick'];
    final reply=_invoke({'op':'plan_inner_silence908','id':id,'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||reply['ranges'] is! List||reply['blocked'] is! List)throw StateError('途中無音の解析結果が不正です');
    return _freeze(reply) as Json;
  }
  Json planEdgeSilence905(String id){
    if(_closed||revision==null||selection.length!=1||selection.single!=id)throw StateError('解析対象を1つ選んでください');
    final rev=revision,tick=state['tick'];
    final reply=_invoke({'op':'plan_edge_silence905','id':id,'expected_revision':rev,'expected_tick':tick});
    if(revision!=rev||state['tick']!=tick||reply['head'] is! int||reply['tail'] is! int)throw StateError('無音解析結果が不正です');
    return _freeze(reply) as Json;
  }
  List<Json> subtitlePlan827(String id){
    if(_closed||revision==null)throw StateError('Project session closed');
    final r=_invoke({'op':'plan_subtitles436','id':id,'expected_revision':revision});
    if(r['revision']!=revision||r['subtitle_plan436'] is! List)throw StateError('Subtitle plan mismatch');
    return r['subtitle_plan436'].cast<Json>() as List<Json>;
  }
  Json previewVideoAgent437(Json command){
    if(_closed||command['expected_revision']!=revision||command['expected_tick']!=state['tick'])throw StateError('編集対象が変更されました');
    final result=_invoke({...command,'op':'preview_video_agent437'});
    if(result['revision']!=revision||result['tick']!=state['tick']||result['changes'] is! List)throw StateError('編集試行結果が不正です');
    return _freeze(result) as Json;
  }
  Json reviewVideoAgent446(Json command){
    if(_closed||command['expected_revision']!=revision||command['expected_tick']!=state['tick'])throw StateError('評価対象が変更されました');
    final result=_invoke({...command,'op':'review_video_agent446'});
    if(result['revision']!=revision||result['tick']!=state['tick']||result['samples'] is! List)throw StateError('映像評価結果が不正です');
    return _freeze(result) as Json;
  }
  Json sceneViewFit(String folder,int revision,int tick){
    if(_closed||this.revision!=revision||state['tick']!=tick)throw StateError('シーン表示対象が変更されました');
    final result=_invoke({'op':'scene_view_fit','folder':folder,'expected_revision':revision,'expected_tick':tick});
    return Map<String,dynamic>.from(result['scene_view_fit'] as Map);
  }
  Json sceneGroupPreview(Json command,int tick){
    if(_closed||command['expected_revision']!=revision||state['tick']!=tick)throw StateError('シーン表示対象が変更されました');
    final result=_invoke({...command,'op':'scene_group_preview','expected_tick':tick});
    return Map<String,dynamic>.from(result['scene_group_preview'] as Map);
  }
  /// Read-only file export must not replace the shared project snapshot.
  Json exportPhotoFlat929(String folder,String path,String format,int quality,int expectedRevision){
    if(!writable)throw StateError('画像の書き出しには書き込み可能なセッションが必要です');
    return _invoke({'op':'export_photo_flat929','folder':folder,'path':path,'format':format,'quality':quality,'expected_revision':expectedRevision});
  }
  Json exportPhotoPsd(String folder,String path,int expectedRevision){
    if(_closed||revision!=expectedRevision)throw StateError('書き出し対象が変更されました');
    return _invoke({'op':'export_photo_psd','folder':folder,'path':path,'expected_revision':expectedRevision});
  }
  Json exportPhotoSmart(String id,String path,int expectedRevision){
    if(_closed||revision!=expectedRevision)throw StateError('書き出し対象が変更されました');
    return _invoke({'op':'export_photo_smart','id':id,'path':path,'expected_revision':expectedRevision});
  }
  /// Playback ticks only replace the time-dependent fields. The project and
  /// dock lists are immutable and already validated for the same revision.
  Json seekPreview(int tick){
    if(_closed||revision==null)throw StateError('Project session unavailable');
    final next=_invoke({'op':'seek_preview','tick':tick,'expected_revision':revision});
    if(next['revision']!=revision||next['tick']!=tick)throw StateError('Preview seek revision/time mismatch');
    const dynamicKeys=['selection_properties','tick','revision','preview','composite_preview','scene_render_preview','message'];
    if(dynamicKeys.any((key)=>!next.containsKey(key)))throw StateError('Incomplete preview seek snapshot');
    _state=Map<String,dynamic>.unmodifiable({..._state,
      for(final key in dynamicKeys)key:_freeze(next[key]),
      if(next.containsKey('scene_rigid_preview882'))
        'scene_rigid_preview882':_freeze(next['scene_rigid_preview882']),
    });
    return _state;
  }
  Json dispatch(Json request){
    if(_closed)throw StateError('Project session closed');
    // Only successful native replies replace the shared snapshot.
    final beforeSelection=selection;
    if(request['op']=='select'&&request['ids'] is List&&revision!=null){
      final next=_invoke({...request,'op':'select_preview','expected_revision':revision});
      if(next['revision']!=revision||next['tick']!=state['tick']||next['selection'] is! List||next['selection_properties'] is! Map)throw StateError('Selection snapshot mismatch');
      _state=Map<String,dynamic>.unmodifiable({..._state,for(final k in ['selection','selection_properties','message'])k:_freeze(next[k])});
    }else{
      final next=_invoke(request);_state=_freeze(next) as Json;_indexNodes();
    }
    final afterSelection=selection;
    if(beforeSelection.length!=afterSelection.length||
      Iterable<int>.generate(beforeSelection.length).any((i)=>beforeSelection[i]!=afterSelection[i])){
      _selectionEpoch914++;
    }
    final op=request['op'];
    if(const ['new','load','import_legacy'].contains(op)){
      _projectEpoch454++;_selectedAssetId=null;focus.clear();
    }else if(!const ['seek','state','set_mix','set_lane_balance','register_dock','replace_external_docks'].contains(op)){
      final selected=selection.length==1?node(selection.single):null;
      if(selected?['asset'] is String)selectAsset(selected!['asset'] as String);else if(op=='select'||op=='pick_scene'&&request['cursor']!=true)selectAsset(null);
    }
    if(op=='remove_pool_asset'&&selection.isEmpty&&request['id']==_selectedAssetId)_selectedAssetId=null;
    selectAsset(_selectedAssetId);focus.prune();
    return _state;
  }
  void close(){if(!_closed){_closed=true;focus.clear();_release();}}
}
