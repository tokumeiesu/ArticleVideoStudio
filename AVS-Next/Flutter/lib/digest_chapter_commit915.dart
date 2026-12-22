import 'dart:convert';
import 'core.dart';
import 'timeline_markers843.dart';

/// Validate a frozen review against current shared markers, not inferred source
/// timings. Native apply independently repeats these checks on its clone.
List<Json> snapshotDigestChapters915(List<Json> rows,Json digest,Json project,{bool markers=true}){
  final raw=digest['clips'];
  if(raw is! List||rows.isEmpty||rows.length>3||rows.length!=raw.length){
    throw const FormatException('見どころと同じ件数の章見出しを入力してください。');
  }
  final existing=markers?readTimelineMarkers843(project):const <TimelineMarker843>[],occupied={for(final marker in existing)marker.tick};
  if(existing.length+rows.length>512)throw StateError('タイムラインのマーカー数の上限を超えます。');
  final ids=<String>{},out=<Json>[];
  for(var i=0;i<rows.length;i++){
    final c=raw[i],r=rows[i],id=r['cue_id'],title=r['title'];
    if(c is! Map||r.length!=2||id is! String||id.isEmpty||id.length>128||!ids.add(id)||
       c['cue_id']!=id||title is! String||title.trim().isEmpty||title!=title.trim()||
       title.runes.length>120||utf8.encode(title).length>512||
       title.runes.any((v)=>v<32||(v>=127&&v<=159))){
      throw const FormatException('章見出しは見どころの順に、空欄なしの1行で入力してください。');
    }
    final tick=c['start'];
    if(tick is! int||tick<0||tick>3600000000){
      throw const FormatException('章マーカーの配置時刻が範囲外です。');
    }
    if(!occupied.add(tick)){
      throw StateError('章マーカーの配置先に既存のマーカーがあります。章をオフにするか、既存のマーカーを移動してください。');
    }
    out.add(Map<String,dynamic>.unmodifiable({'cue_id':id,'title':title}));
  }
  return List<Json>.unmodifiable(out);
}
