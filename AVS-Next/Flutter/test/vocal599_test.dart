import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/voice_score295.dart';
import '../lib/vocal_live599.dart';
import '../lib/vocal_audition598.dart';
import '../lib/vocal_segments586.dart';

const score=VoiceScore([VoiceScoreNote(0,960,60,80,'あ')],960);
Json project()=>{'tick_rate':1000,'nodes':[<String,dynamic>{'id':'clip','asset':'a','lane':'l','parent':null,'start':1000,'duration':3000,'source_in':500}],'lanes':[<String,dynamic>{'id':'l'}],'assets':[{'id':'a','kind':'midi','path':'x.mid','legacy':<String,dynamic>{'midi_voice_provider':'VOICEVOX'}}]};
void main(){
 test('newly arrived phrase enters next block, respects trim, rest and retirement',(){
  final live=VocalLive599('clip','a','x.mid','VOICEVOX','null'),window=live.window(project())!;
  expect(window.sourceOffset,-24000);expect(window.from,48000);expect(window.to,192000);
  Uint8List block(int frame)=>window.mix(frame,Uint8List(16));
  double sample(int frame)=>ByteData.sublistView(block(frame)).getFloat32(0,Endian.little);
  expect(sample(72000),0);
  final data=Uint8List(48000),b=ByteData.sublistView(data);for(var i=0;i<24000;i++){b.setInt16(i*2,8192,Endian.little);}
  final audio=vocalAudition598(voiceScoreWave(data),score,openUtau:false);
  live.publish(960,audio);
  expect(sample(71999),0);expect(sample(72000),0.25);expect(sample(119999),0.25);expect(sample(120000),0);
  expect(ByteData.sublistView(block(72000)).getFloat32(4,Endian.little),0.25);
  live.retire();expect(sample(72000),0);live.publish(960,audio);expect(sample(72000),0);
 });
 test('finished render, altered model, FX, loop and shared audio lane are excluded',(){
  final live=VocalLive599('clip','a','x.mid','VOICEVOX','null');
  expect(live.window(project()),isNotNull);
  final rendered=project();rendered['assets'][0]['legacy']['midi_plugin_render_v1']={};expect(live.window(rendered),isNull);
  final fx=project();fx['lanes'][0]['legacy']={'daw_lane_fx_v1':{}};expect(live.window(fx),isNull);
  final loop=project();loop['lanes'][0]['loop_enabled']=true;expect(live.window(loop),isNull);
  final shared=project();shared['nodes'].add(<String,dynamic>{...shared['nodes'][0],'id':'other'});expect(live.window(shared),isNull);
  final model=project();model['assets'][0]['legacy']['midi_voice_model592']={'styleId':5};expect(live.window(model),isNull);
 });
 test('segment callback reports original offset rather than render order',()async{
  final data=Uint8List(48000)..[0]=1;final wave=voiceScoreWave(data),seen=<int>[];
  final result=await renderVocalSegments586([(offset:960,score:score),(offset:2880,score:score)],(s,_)async=>wave,(){},(_,__){},onSegment599:(p,_)=>seen.add(p.offset));
  expect(seen,[960,2880]);expect(result.length,44+3840*50);expect(result[44],0);expect(result[44+960*50],1);
 });
}
