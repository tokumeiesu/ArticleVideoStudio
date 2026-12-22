import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart' as crypto;
import 'core.dart';

const referenceSearchJob='reference.search',referenceImageJob='reference.image',visionLabelJob='reference.vision';
class ReferenceCandidate {
  const ReferenceCandidate(this.title,this.image,this.source,this.license,this.author,this.provider);
  final String title,image,source,license,author,provider;
  Json get provenance=>{'image_url':image,'source_url':source,'license':license,'author':author,'provider':provider,'title':title};
}
String _field(Object? x,[int limit=512])=>x is String?String.fromCharCodes(x.replaceAll(RegExp(r'<[^>]{0,4096}>'),' ').replaceAll('&amp;','&').replaceAll('&quot;','"').replaceAll(RegExp(r'\s+'),' ').trim().runes.take(limit)):'';
List<ReferenceCandidate> parseReferenceResults(Object? raw,String provider,Uri Function(String) validate){
  if(raw is! Map||raw.containsKey('error'))throw const FormatException('検索API応答不正');
  final out=<ReferenceCandidate>[];
  void add(String title,String image,String source,String license,String author){
    try{final i=validate(image),s=validate(source);if(i.toString().length>4096||s.toString().length>4096)return;out.add(ReferenceCandidate(title.isEmpty?'資料画像':title,i.toString(),s.toString(),license.isEmpty?'不明（要確認）':license,author,provider));}on FormatException{/* skip invalid URL */}
  }
  if(provider=='Commons'){
    final q=raw['query'];if(q==null)return const [];if(q is! Map||q['pages'] is! Map)throw const FormatException('Commons pages 不正');
    for(final p in (q['pages'] as Map).values.take(20)){
      if(p is! Map||p['imageinfo'] is! List||(p['imageinfo'] as List).isEmpty)continue;final i=p['imageinfo'][0];if(i is! Map)continue;
      final meta=i['extmetadata'];String m(String k)=>_field(meta is Map&&meta[k] is Map?meta[k]['value']:null);
      add(_field(p['title'],120),_field(i['thumburl']??i['url'],4096),_field(i['descriptionurl'],4096),m('LicenseShortName'),m('Artist'));
    }
  }else if(provider=='Openverse'){
    final results=raw['results'];if(results is! List)throw const FormatException('Openverse results 不正');
    for(final p in results.take(20)){if(p is! Map)continue;add(_field(p['title'],120),_field(p['url'],4096),_field(p['foreign_landing_url'],4096),_field('${p['license']??''} ${p['license_version']??''}'),_field(p['creator']));}
  }else{throw const FormatException('検索プロバイダー不正');}
  return List.unmodifiable(out);
}
class ReferencePreview {
  const ReferencePreview(this.candidate,this.png,this.width,this.height);final ReferenceCandidate candidate;final Uint8List png;final int width,height;
}
/// Limit encoded bytes before decoding and pixel dimensions before allocation.
/// Normalize supported still images to PNG, never execute SVG or HTML.
Future<ReferencePreview> decodeReference(ReferenceCandidate candidate,Uint8List bytes,{int maxSide=4096})async{
  if(bytes.length>12000000||bytes.length<12)throw const FormatException('画像容量上限または不正');
  final png=const [137,80,78,71,13,10,26,10].asMap().entries.every((e)=>bytes[e.key]==e.value),jpg=bytes[0]==255&&bytes[1]==216&&bytes[2]==255,webp=ascii.decode(bytes.sublist(0,4),allowInvalid:true)=='RIFF'&&ascii.decode(bytes.sublist(8,12),allowInvalid:true)=='WEBP';
  if(!png&&!jpg&&!webp)throw const FormatException('PNG/JPEG/WebP のみ');
  final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);ui.ImageDescriptor? descriptor;ui.Codec? codec;ui.Image? image;
  try{final d=descriptor=await ui.ImageDescriptor.encoded(buffer);if(d.width<=0||d.height<=0||d.width>8192||d.height>8192||d.width*d.height>16000000)throw const FormatException('画像寸法上限');
    final longer=d.width>d.height?d.width:d.height;final ratio=longer>maxSide?maxSide/longer:1.0;
    final w=(d.width*ratio).round().clamp(1,maxSide).toInt(),h=(d.height*ratio).round().clamp(1,maxSide).toInt();
    final c=codec=await d.instantiateCodec(targetWidth:w,targetHeight:h);if(c.frameCount!=1)throw const FormatException('静止画像のみ');final frame=await c.getNextFrame();image=frame.image;final data=await image.toByteData(format:ui.ImageByteFormat.png);if(data==null||data.lengthInBytes>32000000)throw const FormatException('PNG変換失敗または容量上限');return ReferencePreview(candidate,data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes),image.width,image.height);
  }finally{image?.dispose();codec?.dispose();descriptor?.dispose();buffer.dispose();}
}
class VisionProposal {
  const VisionProposal(this.id,this.path,this.revision,this.model,this.description,this.size,this.modified,{this.frames458,this.sourceStamp458});
  final String id,path,model,description;final int revision,size,modified;
  final List<Json>? frames458;final String? sourceStamp458;
  Json get command=>{'op':frames458==null?'set_vision_description':'set_video_vision458','id':id,'path':path,'description':description,'model':model,'expected_revision':revision,if(frames458!=null)'frames':frames458,if(frames458!=null&&sourceStamp458!=null)'source_stamp462':visionStamp462(sourceStamp458!)};
}
String parseVisionDescription(String raw){final s=raw.trim();if(s.isEmpty||s.runes.length>1800||s.toLowerCase().contains('<think')||s.toLowerCase().contains('</think')||s.contains('\u0000'))throw const FormatException('画像解析応答不正');return s;}
/// Validate every output identity, then bound the saved description per frame.
List<Json> visionRows458(Object? value,List<int> times){
 if(value is! List||value.length!=times.length||times.isEmpty||times.length>4)throw const FormatException('動画解析の応答数不正');
 return List<Json>.unmodifiable(List.generate(times.length,(i){final row=value[i];if(row is! Map||row['time_us']!=times[i]||row['text'] is! String)throw const FormatException('動画解析の時刻不一致');final text=parseVisionDescription(row['text'] as String);final chars=text.runes.toList();return {'time_us':times[i],'text':chars.length<=350?text:'${String.fromCharCodes(chars.take(349))}…'};}));
}
// Keep an opaque identity in project metadata, not the original file path.
String visionStamp462(String stamp)=>crypto.sha256.convert(utf8.encode(stamp)).toString();
List<T> spreadVision462<T>(List<T> rows,int count){
 if(count<=0||rows.isEmpty)return <T>[];
 if(rows.length<=count)return List<T>.of(rows);
 if(count==1)return [rows.first];
 return List<T>.generate(count,(i)=>rows[(i*(rows.length-1)/(count-1)).round()]);
}
List<Json> mergeVision462(Object? metadata,List<Json> fresh,String model,String stamp,{required bool append}){
 final byTime=<int,Json>{};
 void add(Object? raw){
  if(raw is! Map||raw['time_us'] is! int||raw['text'] is! String)throw const FormatException('保存済み解析時刻・説明が不正');
  final t=raw['time_us'] as int,text=raw['text'] as String;
  if(t<0||t>=3600000000000||text.trim().isEmpty||text.runes.length>350)throw const FormatException('保存済み解析の範囲不正');
  byTime[t]={'time_us':t,'text':text};
 }
 if(append&&metadata is Map&&metadata['VisionFrames458']!=null){
  if(metadata['VisionModel']!=model||metadata['VisionSourceStamp462']!=visionStamp462(stamp))throw StateError('素材またはモデルが変更されています。追加ではなく置き換えを選択してください');
  final previous=metadata['VisionFrames458'];if(previous is! List||previous.length>32)throw const FormatException('保存済み解析数不正');
  for(final row in previous){add(row);}
 }
 for(final row in fresh){add(row);}
 if(byTime.isEmpty||byTime.length>32)throw StateError('保存上限32時点です。置き換えを選択してください');
 final keys=byTime.keys.toList()..sort();return List<Json>.unmodifiable(keys.map((k)=>byTime[k]!));
}
/// Explicitly selected text only, not pixels, is passed to later LLM stages.
Json materialContext(Json asset){final m=asset['legacy'];return {'name':asset['name'],'kind':asset['kind'],if(m is Map&&m['MediaAnalysis'] is Map&&m['MediaAnalysis']['segments'] is List)'Transcript':_field((m['MediaAnalysis']['segments'] as List).whereType<Map>().map((v)=>'${v['start']}–${v['end']}: ${v['text']}').join('\n'),6000),if(m is Map)for(final k in ['Description','VisionDescription','VisionModel','Source','ReferenceProvenance'])if(m[k]!=null)k:m[k] is Map?{for(final field in ['source_url','license','author'])if(m[k][field] is String)field:_field(m[k][field],4096)}:_field(m[k],1800)};}

/// The agent needs the clip's retained source interval, not the first minutes
/// of the entire file. Keep a bounded excerpt and explicitly mark omissions.
Json videoMaterialContext438(Json asset,Json placement,int rate){
 final meta=asset['legacy'],media=placement['legacy'];
 final analysis=meta is Map?meta['MediaAnalysis']:null;
 final params=media is Map?media['media430']:null;
 double speed(String key){final v=params is Map?params[key]:null;return v is num&&v.isFinite?v.clamp(.125,8.0).toDouble():1.0;}
 final start=(placement['source_in'] as num)/rate,end=start+(placement['duration'] as num)/rate*(speed('speed_start')+speed('speed_end'))/2;
 final rows=<Map>[];
 if(analysis is Map&&analysis['segments'] is List){for(final v in (analysis['segments'] as List).whereType<Map>()){final a=v['start'],b=v['end'];if(a is num&&b is num&&a<end&&b>start&&v['text'] is String)rows.add(v);}}
 final visuals=meta is Map?meta['VisionFrames458']:null;
 final sampled=<Json>[if(visuals is List)for(final v in visuals.whereType<Map>())if(v['time_us'] is int&&(v['time_us'] as int)/1000000>=start&&(v['time_us'] as int)/1000000<end&&v['text'] is String){'seconds':(v['time_us'] as int)/1000000,'text':_field(v['text'],120)}];
 final count=rows.length,chosen=<Map>[];
 // Sample uniformly across the retained range, including the last segment.
 final n=count.clamp(0,visuals is List?4:6).toInt();for(var i=0;i<n;i++){chosen.add(rows[n==1?0:(i*(count-1)/(n-1)).round()]);}
 return {'name':_field(asset['name'],80),'source_start':start,'source_end':end,'transcript_total':count,'transcript_excerpt':chosen.map((v)=>{'start':v['start'],'end':v['end'],'text':_field(v['text'],64)}).toList(),'excerpt_only':count>chosen.length||chosen.any((v)=>(v['text'] as String).runes.length>64),if(visuals is List)...{'visual_samples':spreadVision462(sampled,4),'visual_sample_total':sampled.length,'visual_samples_only':true}else if(meta is Map&&meta['VisionDescription'] is String)'visual_description':_field(meta['VisionDescription'],240),if(meta is Map&&meta['VisionModel'] is String)'visual_model':_field(meta['VisionModel'],160)};
}
