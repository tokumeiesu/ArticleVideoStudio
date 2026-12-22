import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/reference_media.dart';
void main(){
 test('accumulate same source/model, replace duplicate and sort',(){
  final stamp='same',model='model',meta={'VisionSourceStamp462':visionStamp462('same'),'VisionModel':'model','VisionFrames458':[{'time_us':100,'text':'old'},{'time_us':300,'text':'keep'}]};
  final rows=mergeVision462(meta,[{'time_us':200,'text':'new'},{'time_us':100,'text':'updated'}],model,stamp,append:true);
  expect(rows.map((r)=>r['time_us']),[100,200,300]);expect(rows.first['text'],'updated');
  expect(()=>mergeVision462(meta,rows,'different',stamp,append:true),throwsStateError);
  expect(()=>mergeVision462(meta,rows,model,'different',append:true),throwsStateError);
  expect(mergeVision462(meta,[rows[1]],model,'different',append:false),[rows[1]]);
 });
 test('bounded storage and evenly distributed context',(){
  final rows=List.generate(32,(i)=><String,dynamic>{'time_us':i*1000000,'text':'$i'});
  expect(spreadVision462(rows,4).map((r)=>r['text']),['0','10','21','31']);
  expect(()=>mergeVision462(null,[...rows,{'time_us':32000000,'text':'32'}],'m','s',append:false),throwsStateError);
  final ctx=videoMaterialContext438({'name':'video','legacy':{'VisionFrames458':rows}},{'source_in':1000,'duration':30000},1000);
  expect(ctx['visual_sample_total'],30);expect((ctx['visual_samples'] as List).first['seconds'],1.0);expect((ctx['visual_samples'] as List).last['seconds'],30.0);
 });
}
