import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'core.dart';
import 'vocal_expression600.dart';
import 'generation_analysis.dart' show GeneratedAudio470;
import 'timeline_folder_rows.dart';

// Ephemeral playback input only. Never included in project JSON, autosave or export.
// Source clock is 960 ticks/sec; the common device clock is 48000 frames/sec.
class VocalLive599 {
 VocalLive599(this.id,this.assetId,this.path,this.provider,this.model);
 final String id,provider,model;
 final Object? assetId,path;
 final _phrases=<int,GeneratedAudio470>{};
 int _bytes=0;
 bool _retired=false;
 bool get retired=>_retired;
 void retire(){_retired=true;_phrases.clear();_bytes=0;}
 void publish(int offset,GeneratedAudio470 audio){
  if(_retired||offset<0||offset>=160*960||audio.frames<1||audio.rate<8000||audio.rate>48000||audio.channels<1||audio.channels>2||audio.bytes.length!=44+audio.frames*audio.channels*2||offset+(audio.frames*960/audio.rate).round()>160*960)return;
  final ticks=(audio.frames*960/audio.rate).round();
  if(ticks<1||_phrases.containsKey(offset)||_bytes+audio.bytes.length>32*1024*1024)return;
  if(_phrases.entries.any((e)=>offset<e.key+(e.value.frames*960/e.value.rate).round()&&e.key<offset+ticks))return;
  _phrases[offset]=audio;_bytes+=audio.bytes.length;
 }
 static int frameAt(int ticks,int rate){final n=ticks*48000;return n>=0?(n+rate-1)~/rate:n~/rate;}
 // Only the normal, unrendered singer on a dedicated lane is admitted. This
 // prevents double audio, avoids bypassing existing lane inserts or clip FX,
 // and preserves the normal Core route/mute/pan/limiter for every block.
 VocalLiveWindow599? window(Json project){
  if(_retired)return null;
  final nodes=((project['nodes'] as List?)??[]).cast<Json>(),assets={for(final a in ((project['assets'] as List?)??[]).cast<Json>())a['id']:a};
  final node=nodes.where((n)=>n['id']==id&&n['asset']==assetId).firstOrNull,asset=assets[assetId];
  if(node==null||asset==null||asset['path']!=path||asset['kind']!='midi'||asset['legacy']?['midi_voice_provider']!=provider||(asset['legacy']?['midi_expression600']==null?jsonEncode(asset['legacy']?['midi_voice_model592']):vocalModelKey600(asset))!=model||asset['legacy']?['midi_plugin_render_v1']!=null)return null;
  final lane=((project['lanes'] as List?)??[]).cast<Json>().where((l)=>l['id']==node['lane']).firstOrNull;
  if(lane==null||lane['loop_enabled']==true||lane['legacy']?['daw_lane_fx_v1']!=null||node['legacy']?['daw_chord_follow_v1']!=null)return null;
  final media=node['legacy']?['media430'];if(media is Map&&(media['audio_disabled']==true||(media['speed_start']??1)!=1||(media['speed_end']??1)!=1||(media['fade_in']??0)!=0||(media['fade_out']??0)!=0))return null;
  if(nodes.any((n)=>n['id']!=id&&n['lane']==lane['id']&&['audio','video','midi'].contains(assets[n['asset']]?['kind'])))return null;
  final rate=(project['tick_rate'] as int?)??1000;if(rate<=0)return null;
  final start=node['start'] as int,source=node['source_in'] as int;
  var end=start+(node['duration'] as int),parent=node['parent'] as String?;
  final byId={for(final n in nodes)n['id']:n};
  for(var depth=0;parent!=null&&depth<32;depth++){final p=byId[parent];if(p==null)return null;end=math.min(end,(p['start'] as int)+(p['duration'] as int));parent=p['parent'] as String?;}
  final from=timelineEffectiveStart(nodes,node);if(parent!=null||end<=from)return null;
  return VocalLiveWindow599(this,lane['id'] as String,frameAt(from,rate),frameAt(end,rate),frameAt(source-start,rate));
 }
}
class VocalLiveWindow599{
 const VocalLiveWindow599(this.live,this.lane,this.from,this.to,this.sourceOffset);
 final VocalLive599 live;
 final String lane;
 final int from,to,sourceOffset;
 // Runs before Core lane gain/pan/solo/routing. One source frame per sample,
 // linear interpolation for the 24 kHz or 44.1 kHz synthesis output.
 Uint8List mix(int absoluteFrame,Uint8List dry){
  if(live.retired||dry.length%8!=0)return dry;
  final a=math.max(absoluteFrame,from),z=math.min(absoluteFrame+dry.length~/8,to);
  if(a>=z)return dry;
  final view=ByteData.sublistView(dry);
  for(final entry in live._phrases.entries){
   final audio=entry.value,origin=entry.key*50-sourceOffset;
   final first=math.max(a,origin),last=math.min(z,origin+(audio.frames*960/audio.rate).round()*50);
   if(first>=last)continue;
   final pcm=ByteData.sublistView(audio.bytes,44);
   for(var t=first;t<last;t++){
    final scaled=(t-origin)*audio.rate,frame=scaled~/48000,frac=(scaled%48000)/48000;
    if(frame>=audio.frames)continue;
    final next=math.min(frame+1,audio.frames-1);
    for(var ch=0;ch<2;ch++){
     final c=math.min(ch,audio.channels-1),x=pcm.getInt16((frame*audio.channels+c)*2,Endian.little),y=pcm.getInt16((next*audio.channels+c)*2,Endian.little),i=((t-absoluteFrame)*2+ch)*4;
     final sample=(x+(y-x)*frac)/32768;
     view.setFloat32(i,(view.getFloat32(i,Endian.little)+sample).clamp(-1.0,1.0).toDouble(),Endian.little);
    }
   }
  }
  return dry;
 }
}
