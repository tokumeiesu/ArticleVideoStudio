import 'dart:convert';
import 'core.dart';
import 'digest_caption_publish912.dart';

/// Read-only guard between the ordered native receipt and the image renderer.
/// Matched by BOTH placement and cue; equal timestamps/cue IDs need not imply
/// the same original file. Images are written only after final approval.
List<String> multiDigestCaptionTexts921(Json review,Json digest,List<Json> items,String style){
  final rows=review['captions'],clips=digest['clips'],lane=review['caption_lane_name'];
  const invalid=FormatException('複数素材の同期テロップと元素材の対応を確認できません。');
  if(review.length!=4||!sameDigestReceipt912(review['digest'],digest)||
    !const ['white','mint','amber','paper','caution'].contains(style)||review['style']!=style||
    lane is! String||lane.trim().isEmpty||lane.length>128||lane.runes.any((v)=>v<32||(v>=127&&v<=159))||
    items.length<2||items.length>3||rows is! List||clips is! List||rows.length!=items.length||clips.length!=items.length){
    throw invalid;
  }
  final out=<String>[];
  for(var i=0;i<items.length;i++){
    final row=rows[i],clip=clips[i],item=items[i];
    if(row is! Map||clip is! Map||row.length!=7||row['id']!=item['id']||row['cue_id']!=item['cue_id']||
       clip['id']!=item['id']||clip['cue_id']!=item['cue_id']||
       row['start'] is! int||row['start']!=clip['start']||row['duration'] is! int||
       row['duration']<=0||row['duration']!=clip['duration'])throw invalid;
    final a=row['source_start'],b=row['source_end'],text=row['text'];
    if(a is! num||b is! num||!a.isFinite||!b.isFinite||a<0||b<=a||
       text is! String||text.trim().isEmpty||text.runes.length>512||
       utf8.encode(text).length>2048||text.contains(String.fromCharCode(0))){
      throw invalid;
    }
    out.add(text);
  }
  return List<String>.unmodifiable(out);
}
